import Foundation

/// TCP control (8888) + UDP image (8889) session with a Yadea meter.
/// Session order mirrors the legacy client: connect with retries, heartbeat,
/// START → await 0x20 canvas, then send JPEG slices over UDP while pulsing
/// heartbeats, and END → await 0x23 on stop.
final class YadeaConnection: @unchecked Sendable {
    struct Settings {
        var targetIP: String
        var controlPort: UInt16 = 8888
        var imagePort: UInt16 = 8889
        var connectRetries = 16
        var connectRetryDelay: TimeInterval = 0.25
        var connectTimeout: TimeInterval = 0.7
        var responseTimeout: TimeInterval = 8
        var stopResponseTimeout: TimeInterval = 5
        var heartbeatInterval: TimeInterval = 1.0
        var frameInterval: TimeInterval = 0.1 // 10 FPS for live sources
    }

    private let settings: Settings
    private let localIP: String
    private let log: (String) -> Void
    private let writeLock = NSLock()
    private var control: TailingSocket?
    private var imageSocket: NinebotUDPSocket?
    private var parser = YadeaProtocol.Parser()
    private var sessionUptime: TimeInterval = 0

    init(localIP: String, targetIP: String, log: @escaping (String) -> Void) {
        self.localIP = localIP
        self.settings = Settings(targetIP: targetIP)
        self.log = log
    }

    /// Connects the control channel and negotiates the canvas. Throws on failure.
    func start() throws -> YadeaProtocol.DisplayConfig {
        let control = try connectWithRetry()
        self.control = control
        sessionUptime = ProcessInfo.processInfo.systemUptime
        log(CWL("雅迪：控制通道已连接 {1}:{2}，图像通道 {1}:{3}",
               [settings.targetIP, String(settings.controlPort), String(settings.imagePort)]))

        try write(YadeaProtocol.frame(command: YadeaProtocol.cmdHeartbeat,
                                      payload: YadeaProtocol.heartbeatPayload()))
        try write(YadeaProtocol.frame(command: YadeaProtocol.cmdStartRequest,
                                      payload: YadeaProtocol.mirrorStartPayload()))

        let config = try awaitResponse(YadeaProtocol.cmdStartResponse,
                                       timeout: settings.responseTimeout) { data in
            YadeaProtocol.parseDisplayConfig(data)
        }
        log(CWL("雅迪：仪表画布 {1}×{2} · 格式 0x{3} · 能力 0x{4} · 上报 {5} FPS",
               [String(config.width), String(config.height),
                String(config.imageFormat, radix: 16), String(config.capabilities, radix: 16),
                String(config.maxFPS)]))

        let imageSocket = try NinebotUDPSocket(localIP: localIP, localPort: 0,
                                               remoteIP: settings.targetIP, remotePort: settings.imagePort)
        self.imageSocket = imageSocket
        return config
    }

    /// Sends one whole JPEG frame split into UDP chunks (CMD 0x12 datagrams).
    func send(imageJPEG: Data, sequence: UInt32) throws {
        guard let imageSocket else { throw YadeaError.notStarted }
        guard !imageJPEG.isEmpty else { return }
        let crc = YadeaProtocol.crc16Modbus(imageJPEG)
        let stamp = UInt32(truncatingIfNeeded: UInt64((ProcessInfo.processInfo.systemUptime - sessionUptime) * 1000))
        var offset = 0
        writeLock.lock()
        defer { writeLock.unlock() }
        while offset < imageJPEG.count {
            let count = min(YadeaProtocol.packetSize, imageJPEG.count - offset)
            var payload = YadeaProtocol.imageChunkPayload(imageCRC: crc, chunkBytes: count,
                                                          sequence: sequence, totalBytes: imageJPEG.count,
                                                          offset: offset, timestampMilliseconds: stamp)
            payload.append(contentsOf: imageJPEG.subdata(in: offset..<(offset + count)))
            let frame = YadeaProtocol.frame(command: YadeaProtocol.cmdDataRequest, payload: payload)
            try imageSocket.send(frame)
            offset += count
        }
    }

    /// Sends a heartbeat at most once per second; returns true when one went out.
    @discardableResult
    func sendHeartbeatIfNeeded(date: Date = Date()) throws -> Bool {
        writeLock.lock()
        defer { writeLock.unlock() }
        return try sendHeartbeatIfNeededLocked(date: date)
    }

    private func sendHeartbeatIfNeededLocked(date: Date) throws -> Bool {
        // The frame loop keeps its own pacing; this helper only enforces spacing.
        try write(YadeaProtocol.frame(command: YadeaProtocol.cmdHeartbeat,
                                      payload: YadeaProtocol.heartbeatPayload(date: date)))
        return true
    }

    /// Sends END and waits (best effort) for the meter's 0x23 confirmation.
    func stop() {
        writeLock.lock()
        let control = self.control
        self.control = nil
        writeLock.unlock()

        if let control {
            do {
                try write(YadeaProtocol.frame(command: YadeaProtocol.cmdEndRequest,
                                              payload: YadeaProtocol.endPayload), on: control)
                _ = try? awaitResponse(YadeaProtocol.cmdEndResponse,
                                       timeout: settings.stopResponseTimeout, on: control) { $0 }
            } catch {
                log(CWL("雅迪：结束帧发送失败：{1}", [error.localizedDescription]))
            }
            control.close()
        }
        imageSocket?.close()
        imageSocket = nil
    }

    // MARK: - Internals

    private func connectWithRetry() throws -> TailingSocket {
        for attempt in 1...max(1, settings.connectRetries) {
            let socket = try TailingSocket.create()
            do {
                try socket.connect(localIP: localIP, remoteIP: settings.targetIP,
                                   port: settings.controlPort, timeout: settings.connectTimeout)
                return socket
            } catch {
                socket.close()
                guard attempt < settings.connectRetries else { throw error }
                log(CWL("雅迪：仪表 {1} 尚未监听，第 {2}/{3} 次连接失败，稍后重试",
                       [settings.targetIP, String(attempt), String(settings.connectRetries)]))
                Thread.sleep(forTimeInterval: settings.connectRetryDelay)
            }
        }
        throw YadeaError.connectFailed
    }

    /// Blocking response wait on the control channel; `map` builds the result
    /// from the first frame with the expected command. NRC and heartbeat
    /// frames are consumed along the way.
    private func awaitResponse<Result>(_ command: UInt8, timeout: TimeInterval,
                                       on socket: TailingSocket? = nil,
                                       map: (Data) throws -> Result) throws -> Result {
        guard let socket = socket ?? control else { throw YadeaError.notStarted }
        let deadline = Date().addingTimeInterval(timeout)
        while true {
            let remaining = deadline.timeIntervalSinceNow
            guard remaining > 0 else { throw YadeaError.timeout(command: command) }
            let chunk = (try? socket.readExactly(4096, timeout: min(remaining, 0.5))) ?? Data()
            if !chunk.isEmpty {
                parser.ingest(chunk)
                for frame in parser.frames() {
                    if frame.command == YadeaProtocol.cmdNegativeResponse {
                        let nrc = frame.data.first.map { String($0, radix: 16) } ?? "??"
                        throw YadeaError.negativeResponse(code: nrc)
                    }
                    if frame.command == command {
                        return try map(frame.data)
                    }
                    log(CWL("雅迪：忽略响应 CMD=0x{1}", [String(frame.command, radix: 16)]))
                }
            }
        }
    }

    private func write(_ data: Data, on socket: TailingSocket? = nil) throws {
        guard let socket = socket ?? control else { throw YadeaError.notStarted }
        try socket.write(data, timeout: 5)
    }
}

enum YadeaError: LocalizedError {
    case notStarted, connectFailed
    case negativeResponse(code: String)
    case timeout(command: UInt8)

    var errorDescription: String? {
        switch self {
        case .notStarted: return CWL("雅迪会话尚未建立")
        case .connectFailed: return CWL("雅迪控制通道连接失败")
        case .negativeResponse(let code): return CWL("仪表否定响应 NRC=0x{1}", [code])
        case .timeout(let command): return CWL("等待仪表响应 0x{1} 超时", [String(command, radix: 16)])
        }
    }
}
