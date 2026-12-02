import Foundation
import CoreImage
import ImageIO

/// Yadea output: decodes the local CarPlay H.264 stream, re-encodes
/// JPEG at the meter-negotiated canvas and pushes UDP slices at 10 FPS.
/// Like every JPEG instrument path, neither its decoder nor encoding may
/// block CarPlay.
final class YadeaOutput {
    var onLog: ((String) -> Void)?
    var onState: ((String) -> Void)?
    var onKeyframeRequest: (() -> Void)?
    private var session: YadeaOutputSession?

    // Called only on NativeReceiver.queue.
    func start(localAddress: String, targetAddress: String) {
        stop()
        YadeaSessionStatus.shared.publish(.connecting, CWL("正在连接雅迪仪表…"))
        let run = YadeaOutputSession(localAddress: localAddress, targetAddress: targetAddress,
                                     log: onLog ?? { _ in })
        session = run
        run.onLog = onLog
        run.onKeyframeRequest = onKeyframeRequest
        let state = onState
        run.onState = { [weak run] message in
            DispatchQueue.main.async { [weak run] in
                guard let run, !run.isClosed else { return }
                state?(message)
            }
        }
        run.start()
    }

    func append(_ data: Data, codec: VideoCodec) {
        guard codec == .h264 else { return }
        session?.append(data)
    }

    func stop() {
        session?.close(); session = nil
        YadeaSessionStatus.shared.publish(.idle, CWL("投屏已停止"))
    }
    deinit { session?.close() }
}

final class YadeaOutputSession: @unchecked Sendable {
    var onLog: ((String) -> Void)?
    var onState: ((String) -> Void)?
    var onKeyframeRequest: (() -> Void)?

    private let connection: YadeaConnection
    private let decodeQueue = DispatchQueue(label: "CarWithin.yadea.decode", qos: .userInitiated)
    private let jpegQueue = DispatchQueue(label: "CarWithin.yadea.jpeg", qos: .userInitiated)
    private let condition = NSCondition()
    private var closed = false
    private var failed = false
    private var pending = 0
    private var skipping = false
    private var encoding = false
    private var latestJPEG: Data?
    private var latestSequence: UInt64 = 0
    private var canvas = (width: YadeaProtocol.fallbackWidth, height: YadeaProtocol.fallbackHeight)
    private var reportedJPEGError = false // confined to jpegQueue
    private var decoderNeedsRecovery = false
    private var lastDecoderRecoveryAt: TimeInterval = -.infinity
    private var lastDecoderErrorAt: TimeInterval = -.infinity
    private var decoder: TailingH264Decoder?
    private var parameters = VideoParameterSets(codec: .h264)
    private var waitingForKeyframe = true
    // A GPU context cannot be used by a background iOS app; always use CPU here.
    private let context = CIContext(options: [.cacheIntermediates: false, .useSoftwareRenderer: true])
    private let colorSpace = CGColorSpaceCreateDeviceRGB()

    init(localAddress: String, targetAddress: String, log: @escaping (String) -> Void) {
        connection = YadeaConnection(localIP: localAddress, targetIP: targetAddress, log: log)
    }

    var isClosed: Bool { condition.lock(); defer { condition.unlock() }; return closed }
    private var isActive: Bool { condition.lock(); defer { condition.unlock() }; return !closed && !failed }

    func start() {
        onState?(CWL("正在连接雅迪仪表…"))
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            do {
                let display = try connection.start()
                condition.lock()
                canvas = (width: display.width, height: display.height)
                condition.unlock()
                guard !isClosed else { connection.stop(); return }
                onLog?(CWL("雅迪 H.264 转码使用 CPU，锁屏后继续转换新画面"))
                sendLoop()
            } catch {
                handleFailure(error)
            }
        }
    }

    /// Owns the session after a successful handshake: sends frames as they are
    /// encoded, repeats heartbeats at least once per second, and stops cleanly.
    private func sendLoop() {
        var sequence = UInt32(0)
        var lastHeartbeat = Date()
        var lastFrameAt = Date.distantPast
        var sentFirst = false
        onState?(CWL("仪表已连接，等待 CarPlay 画面。"))
        while !isClosed {
            condition.lock()
            let hasFrame = latestJPEG != nil
            let due = hasFrame && Date() >= lastFrameAt.addingTimeInterval(0.1)
            if !due {
                _ = condition.wait(until: Date().addingTimeInterval(hasFrame ? 0.05 : 0.5))
            }
            let image = latestJPEG
            let fresh = latestSequence
            condition.unlock()
            if isClosed { break }
            do {
                if Date() >= lastHeartbeat.addingTimeInterval(1.0) {
                    try connection.sendHeartbeatIfNeeded()
                    lastHeartbeat = Date()
                }
                guard let image else { continue }
                sequence &+= 1
                try connection.send(imageJPEG: image, sequence: sequence)
                lastFrameAt = Date()
                if !sentFirst {
                    sentFirst = true
                    let message = CWL("正在投屏 · {1}×{2} · JPEG · 10 FPS",
                                      [String(canvas.width), String(canvas.height)])
                    onState?(message)
                    YadeaSessionStatus.shared.publish(.streaming, message)
                    YadeaSessionStatus.shared.publishCanvas("\(canvas.width)×\(canvas.height)")
                    _ = fresh
                }
            } catch {
                handleFailure(error)
                return
            }
        }
        if !failed { connection.stop() }
    }

    func append(_ data: Data) {
        let keyframe = (try? AnnexB.units(in: data).contains { VideoCodec.h264.isRandomAccess($0) }) == true
        condition.lock()
        guard !closed, !failed else { condition.unlock(); return }
        if pending >= 8 || (skipping && !keyframe) {
            let request = !skipping
            skipping = true
            condition.unlock()
            if request { onKeyframeRequest?() }
            return
        }
        skipping = false
        pending += 1
        condition.unlock()
        decodeQueue.async { [self] in
            defer {
                condition.lock(); pending -= 1; condition.unlock()
            }
            guard isActive else { return }
            do {
                condition.lock()
                let recovery = decoderNeedsRecovery
                let mayRecover = ProcessInfo.processInfo.systemUptime - lastDecoderRecoveryAt >= 2
                if recovery && keyframe && mayRecover {
                    decoderNeedsRecovery = false
                    lastDecoderRecoveryAt = ProcessInfo.processInfo.systemUptime
                }
                condition.unlock()
                if recovery {
                    guard keyframe, mayRecover else { return }
                    decoder?.invalidate(); decoder = nil; waitingForKeyframe = true
                    onLog?(CWL("雅迪解码会话失效，正在从关键帧重建"))
                }
                let units = try AnnexB.units(in: data)
                var changed = false
                var picture: [Data] = []
                for unit in units {
                    if VideoCodec.h264.parameterSet(unit) != nil {
                        if parameters.absorb(unit) { changed = true }
                    } else { picture.append(unit) }
                }
                if parameters.isComplete && (changed || decoder == nil) {
                    guard keyframe else { onKeyframeRequest?(); return }
                    decoder?.invalidate()
                    decoder = try TailingH264Decoder(configuration: parameters.decoderConfigurationRecord(),
                        output: { [weak self] in self?.encode($0) },
                        failure: { [weak self] in self?.decoderFailed($0) })
                    onLog?(CWL("雅迪 H.264：{1}", [String(describing: decoder?.backendDescription ?? CWL("未创建"))]))
                    waitingForKeyframe = true
                }
                guard let decoder, !picture.isEmpty, !waitingForKeyframe || keyframe else { return }
                waitingForKeyframe = false
                try decoder.decode(AnnexB.lengthPrefixed(picture),
                    presentationTimeMicroseconds: Int64(ProcessInfo.processInfo.systemUptime * 1_000_000), isKeyframe: keyframe)
                decoder.waitForFrames()
            } catch {
                waitingForKeyframe = true
                decoderFailed(error)
            }
        }
    }

    private func decoderFailed(_ error: Error) {
        condition.lock()
        guard !closed, !failed else { condition.unlock(); return }
        decoderNeedsRecovery = true
        let now = ProcessInfo.processInfo.systemUptime
        let report = now - lastDecoderErrorAt >= 5
        if report { lastDecoderErrorAt = now }
        condition.unlock()
        if report { onLog?(CWL("雅迪 H.264 解码失败：{1}", [String(describing: error.localizedDescription)])) }
        onKeyframeRequest?()
    }

    private func encode(_ buffer: CVPixelBuffer) {
        condition.lock()
        guard !closed, !failed, !encoding else { condition.unlock(); return }
        encoding = true
        let bounds = canvas
        condition.unlock()
        jpegQueue.async { [self] in
            defer {
                condition.lock(); encoding = false; condition.unlock()
            }
            guard isActive else { return }
            autoreleasepool {
                let source = CIImage(cvPixelBuffer: buffer)
                let rect = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height)
                let scale = min(rect.width / source.extent.width, rect.height / source.extent.height)
                let scaled = source.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
                let centered = scaled.transformed(by: CGAffineTransform(
                    translationX: (rect.width - scaled.extent.width) / 2 - scaled.extent.minX,
                    y: (rect.height - scaled.extent.height) / 2 - scaled.extent.minY))
                let image = centered.composited(over: CIImage(color: .black).cropped(to: rect)).cropped(to: rect)
                do {
                    let encoded = try YadeaJPEGEncoder.encode(image, context: context, colorSpace: colorSpace)
                    reportedJPEGError = false
                    condition.lock()
                    if !closed && !failed {
                        latestJPEG = encoded
                        latestSequence &+= 1; condition.broadcast()
                    }
                    condition.unlock()
                } catch {
                    // A bad frame must not replace a valid cached image or flood the log.
                    if !reportedJPEGError && isActive {
                        reportedJPEGError = true
                        onLog?(CWL("雅迪跳过无法编码的画面：{1}", [String(describing: error.localizedDescription)]))
                    }
                }
            }
        }
    }

    private func handleFailure(_ error: Error) {
        var recovered = false
        condition.lock()
        if !closed && !failed {
            failed = true
            latestJPEG = nil
            recovered = true
        }
        condition.unlock()
        connection.stop()
        decodeQueue.async { [self] in decoder?.invalidate(); decoder = nil }
        guard recovered else { return }
        let message = CWL("雅迪连接失败：{1}", [String(describing: error.localizedDescription)])
        onLog?(message)
        onState?(message)
        YadeaSessionStatus.shared.publish(.idle, message)
    }

    func close() {
        condition.lock(); closed = true; latestJPEG = nil; condition.broadcast(); condition.unlock()
        connection.stop()
        decodeQueue.async { [self] in decoder?.invalidate(); decoder = nil }
    }
}

/// Yadea JPEG budget: quality steps 80 → 65 → 50 → 35; the first frame within
/// 240 KiB wins, otherwise the last candidate goes out unchanged.
enum YadeaJPEGEncoder {
    static let byteLimit = YadeaProtocol.maximumImageBytes

    static func encode(_ image: CIImage, context: CIContext, colorSpace: CGColorSpace) throws -> Data {
        var last: Data?
        for quality in [80, 65, 50, 35] {
            guard let data = context.jpegRepresentation(of: image, colorSpace: colorSpace,
                options: [kCGImageDestinationLossyCompressionQuality as CIImageRepresentationOption: CGFloat(quality) / 100]) else {
                throw EncodingError.unavailable
            }
            if data.count <= byteLimit { return data }
            last = data
        }
        guard let last else { throw EncodingError.unavailable }
        return last
    }

    private enum EncodingError: LocalizedError {
        case unavailable
        var errorDescription: String? { CWL("JPEG 编码失败") }
    }
}
