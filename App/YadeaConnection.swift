// SPDX-License-Identifier: GPL-3.0-or-later
// Adapted from HyperCar YadeaTransport.kt (https://github.com/fw867/hypercar and
// https://github.com/ghhccghk/hypercar, GPL-3.0).
import Foundation

/// Single-session TCP 8888 (control) + UDP 8889 (JPEG datagrams) client for Yadea dashboards.
/// `close()` may be called from any thread to interrupt blocking handshakes or teardown promptly.
final class YadeaConnection: @unchecked Sendable {
    private let lock = NSLock()
    private var tcp: TailingSocket?
    private var udp: NinebotUDPSocket?
    private var connected = false
    private var closed = false
    private var stopDeadlineArmed = false
    private let reader = YadeaProtocol.ReplyReader()
    private var lastHeartbeat: TimeInterval = 0
    private var nextSequence: UInt32 = 1
    private var peer = ""
    private var videoPeer = ""
    private let log: (String) -> Void
    /// Called for every parsed inbound control frame (including key/status frames).
    var onReply: ((YadeaProtocol.Reply) -> Void)?

    private static let heartbeatInterval: TimeInterval = 1.0

    init(log: @escaping (String) -> Void) {
        self.log = log
    }

    deinit { close() }

    /// Lightweight reachability check for opt-in foreground auto-start.
    static func probe(local: String, target: String, tcpPort: UInt16 = YadeaProtocol.controlPort,
                      timeout: TimeInterval = 0.5) -> Bool {
        do {
            let socket = try TailingSocket.create()
            defer { socket.close() }
            try socket.connect(localIP: local, remoteIP: target, port: tcpPort, timeout: timeout)
            return true
        } catch {
            return false
        }
    }

    func start(local: String, target: String,
               tcpPort: UInt16 = YadeaProtocol.controlPort,
               udpPort: UInt16 = YadeaProtocol.videoPort,
               connectTimeout: TimeInterval = 3,
               startTimeout: TimeInterval = 8) throws -> YadeaDisplay {
        let tcpSocket = try TailingSocket.create()
        let udpSocket: NinebotUDPSocket
        do {
            udpSocket = try NinebotUDPSocket(localIP: local, localPort: 0, remoteIP: target, remotePort: udpPort)
        } catch {
            tcpSocket.close()
            throw error
        }

        lock.lock()
        if closed || tcp != nil {
            lock.unlock()
            tcpSocket.close()
            udpSocket.close()
            throw TailingError.closed
        }
        tcp = tcpSocket
        udp = udpSocket
        lock.unlock()

        do {
            log("雅迪连接：\(local) → \(target)（TCP \(tcpPort) / UDP \(udpPort)）")
            peer = "\(target):\(tcpPort)"
            videoPeer = "\(target):\(udpPort)"
            WiFiHooks.event("connect", peer: peer, meta: ["local": local, "udp_peer": videoPeer])
            try tcpSocket.connect(localIP: local, remoteIP: target, port: tcpPort, timeout: connectTimeout)
            tcpSocket.enableKeepAlive(idleSeconds: 5, intervalSeconds: 2, count: 3)
            let startup = YadeaProtocol.startup(now: Date())
            WiFiHooks.tcp(direction: "tx", data: startup, peer: peer, note: "startup")
            try tcpSocket.write(startup, timeout: 3)
            lastHeartbeat = ProcessInfo.processInfo.systemUptime
            let payload = try awaitReply(tcpSocket, command: YadeaProtocol.startResponse,
                                         timeout: startTimeout, minPayloadBytes: 8)
            let display = payload.flatMap(YadeaProtocol.display(from:)) ?? .fallback
            if display.negotiated {
                let formatText = display.imageFormat.map { String(format: "0x%02X", $0) } ?? "-"
                let capsText = display.capabilities.map { String(format: "0x%02X", $0) } ?? "-"
                log("雅迪仪表已协商：\(display.width)×\(display.height) @ \(display.fps) FPS（format=\(formatText), caps=\(capsText)）")
            } else {
                log("雅迪仪表未返回有效画面参数，使用回退规格 \(display.width)×\(display.height) @ \(display.fps) FPS")
            }
            lock.withLock { connected = true }
            return display
        } catch {
            close()
            throw error
        }
    }

    func sendJPEG(_ jpeg: Data, pacingBatch: Int = 0, pacingDelayMicros: UInt32 = 0,
                  capturedAtMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) throws {
        guard !jpeg.isEmpty else { return }
        let udpSocket = try activeUDP()
        let sequence = nextSequence
        nextSequence &+= 1
        if nextSequence == 0 { nextSequence = 1 }
        var firstDatagram: Data?
        var sent = 0
        try YadeaProtocol.forEachImageDatagram(jpeg: jpeg, sequence: sequence, capturedAtMs: capturedAtMs) { datagram in
            if firstDatagram == nil { firstDatagram = datagram }
            try udpSocket.send(datagram)
            sent += 1
            if pacingBatch > 0, pacingDelayMicros > 0, sent % pacingBatch == 0 {
                Thread.sleep(forTimeInterval: Double(pacingDelayMicros) / 1_000_000)
            }
        }
        WiFiHooks.jpegFrame(jpeg: jpeg, firstDatagram: firstDatagram, sequence: sequence, peer: videoPeer)
    }

    /// Non-blocking poll of pending TCP replies (catching EOF / RST / NRC) plus 1 Hz heartbeats.
    func checkHealth() throws {
        let tcpSocket = try activeTCP()
        do {
            try drainReplies()
            while let chunk = try tcpSocket.readNonBlocking(maxBytes: 4096) {
                WiFiHooks.tcp(direction: "rx", data: chunk, peer: peer)
                reader.append(chunk)
                try drainReplies()
            }
            let now = ProcessInfo.processInfo.systemUptime
            if now - lastHeartbeat >= Self.heartbeatInterval {
                let heartbeat = YadeaProtocol.heartbeat(now: Date())
                WiFiHooks.tcp(direction: "tx", data: heartbeat, peer: peer, note: "heartbeat")
                try tcpSocket.write(heartbeat, timeout: 2)
                lastHeartbeat = now
            }
        } catch {
            close()
            throw error
        }
    }

    /// Interrupts connecting sessions immediately, or arms a bounded stop deadline so a connected
    /// session can send NAV_END (0x11) and stop (0x13) cleanly without ever blocking teardown.
    func requestStop(deadline: TimeInterval = 0.6) {
        let shouldCloseImmediately: Bool = lock.withLock {
            if closed { return false }
            if !connected { return true }
            if !stopDeadlineArmed {
                stopDeadlineArmed = true
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + deadline) { [weak self] in
                    self?.close()
                }
            }
            return false
        }
        if shouldCloseImmediately { close() }
    }

    /// Best-effort graceful NAV_END (0x11) + AIO stop (0x13) handshake before closing sockets.
    func finish(timeout: TimeInterval = 0.5) {
        let tcpSocket: TailingSocket? = lock.withLock {
            guard !closed, let tcp else { return nil }
            if !stopDeadlineArmed {
                stopDeadlineArmed = true
                let limit = max(0.2, timeout + 0.25)
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + limit) { [weak self] in
                    self?.close()
                }
            }
            return tcp
        }
        if let tcpSocket {
            do {
                let navEnd = YadeaProtocol.navEnd()
                WiFiHooks.tcp(direction: "tx", data: navEnd, peer: peer, note: "navEnd")
                _ = try? tcpSocket.write(navEnd, timeout: min(0.2, timeout))
                let end = YadeaProtocol.end()
                WiFiHooks.tcp(direction: "tx", data: end, peer: peer, note: "end")
                try tcpSocket.write(end, timeout: min(0.3, timeout))
                _ = try awaitReply(tcpSocket, command: YadeaProtocol.endResponse, timeout: timeout,
                                   minPayloadBytes: 0, tolerateNegative: true)
            } catch {
                // Best-effort teardown; peer may have disconnected or rejected NAV_END with 0xF1.
            }
        }
        close()
    }

    func close() {
        let (tcpSocket, udpSocket): (TailingSocket?, NinebotUDPSocket?) = lock.withLock {
            guard !closed else { return (nil, nil) }
            closed = true
            connected = false
            let t = tcp; let u = udp
            tcp = nil; udp = nil
            return (t, u)
        }
        tcpSocket?.close()
        udpSocket?.close()
        if !peer.isEmpty { WiFiHooks.event("close", peer: peer) }
    }

    private func activeTCP() throws -> TailingSocket {
        lock.lock(); defer { lock.unlock() }
        guard !closed, let tcp else { throw TailingError.closed }
        return tcp
    }

    private func activeUDP() throws -> NinebotUDPSocket {
        lock.lock(); defer { lock.unlock() }
        guard !closed, let udp else { throw TailingError.closed }
        return udp
    }

    private func awaitReply(_ socket: TailingSocket, command: UInt8,
                            timeout: TimeInterval, minPayloadBytes: Int,
                            tolerateNegative: Bool = false) throws -> Data? {
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        while true {
            while let reply = try pollReply(tolerateNegative: tolerateNegative) {
                if reply.command == command, reply.payload.count >= minPayloadBytes {
                    return reply.payload
                }
            }
            let remaining = deadline - ProcessInfo.processInfo.systemUptime
            if remaining <= 0 { return nil }
            do {
                let chunk = try socket.readSome(maxBytes: 4096, timeout: remaining)
                WiFiHooks.tcp(direction: "rx", data: chunk, peer: peer)
                reader.append(chunk)
            } catch TailingError.timeout {
                return nil
            }
        }
    }

    private func drainReplies() throws {
        while try pollReply() != nil {}
    }

    private func pollReply(tolerateNegative: Bool = false) throws -> YadeaProtocol.Reply? {
        guard let reply = reader.poll() else { return nil }
        onReply?(reply)
        if reply.command == YadeaProtocol.negativeResponse {
            let code = reply.payload.first.map { String(format: "0x%02X", $0) } ?? "unknown"
            if tolerateNegative {
                log(CWL("雅迪仪表拒绝请求（NRC {1}），已忽略并继续收尾", [code]))
                return reply
            }
            throw TailingError.protocolFailure(CWL("雅迪仪表拒绝请求（NRC {1}）", [code]))
        }
        return reply
    }
}
