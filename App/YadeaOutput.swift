// SPDX-License-Identifier: GPL-3.0-or-later
import CoreGraphics
import CoreImage
import CoreVideo
import Foundation

/// Decodes CarPlay H.264 on a dedicated decode queue and streams bounded JPEG frames to a Yadea
/// dashboard over TCP 8888 (control) + UDP 8889 (fragmented JPEG) on an independent sender thread.
/// Uses CPU rendering / 1:1 CVPixelBuffer fast path so projection continues smoothly while locked.
final class YadeaOutput {
    private let decodeQueue = DispatchQueue(label: "CarWithin.yadea.decode", qos: .userInitiated)
    private let stateLock = NSLock()
    private var session: Session?
    private var lastLaunch: LaunchConfig?
    private var bmsImage: CGImage?
    private var bmsConfiguration = ANTBMSCardConfiguration()

    private struct LaunchConfig {
        let endpointProvider: () -> (local: String, target: String)
        let controlPort: UInt16
        let videoPort: UInt16
        let fpsPreset: YadeaFPSPreset
        let qualityPreset: YadeaQualityPreset
        let scale: Double
        let vertical: Double
        let autoReconnect: Bool
        let onState: (String) -> Void
        let onLog: (String) -> Void
        let onDisplay: ((YadeaDisplay) -> Void)?
        let requestKeyframe: () -> Void
    }

    deinit { stop() }

    func setBMSOverlay(_ image: CGImage?, configuration: ANTBMSCardConfiguration) {
        let current: Session? = stateLock.withLock {
            bmsImage = image
            bmsConfiguration = configuration
            return session
        }
        current?.setBMSOverlay(image, configuration: configuration)
    }

    func start(localAddress: String, targetAddress: String,
               controlPort: UInt16 = YadeaProtocol.controlPort,
               videoPort: UInt16 = YadeaProtocol.videoPort,
               fpsPreset: YadeaFPSPreset = .auto,
               qualityPreset: YadeaQualityPreset = .clear,
               scale: Double = 1,
               vertical: Double = 0,
               autoReconnect: Bool = true,
               endpointProvider: (() -> (local: String, target: String))? = nil,
               onState: @escaping (String) -> Void,
               onLog: @escaping (String) -> Void,
               onDisplay: ((YadeaDisplay) -> Void)? = nil,
               requestKeyframe: @escaping () -> Void) {
        let resolvedProvider = endpointProvider ?? { (localAddress, targetAddress) }
        let launch = LaunchConfig(
            endpointProvider: resolvedProvider,
            controlPort: controlPort,
            videoPort: videoPort,
            fpsPreset: fpsPreset,
            qualityPreset: qualityPreset,
            scale: scale,
            vertical: vertical,
            autoReconnect: autoReconnect,
            onState: onState,
            onLog: onLog,
            onDisplay: onDisplay,
            requestKeyframe: requestKeyframe
        )
        let previous: Session? = stateLock.withLock {
            let old = session
            session = nil
            lastLaunch = launch
            return old
        }
        if let previous {
            previous.cancel()
            decodeQueue.async { previous.close() }
        }
        launchSession(launch)
    }

    func retryNow() {
        let (current, launch): (Session?, LaunchConfig?) = stateLock.withLock {
            (session, lastLaunch)
        }
        if let current, current.triggerRetryNow() {
            return
        }
        if let launch {
            launchSession(launch)
        }
    }

    func append(_ data: Data, codec: VideoCodec, keyframe: Bool) {
        guard codec == .h264 else { return }
        let current = stateLock.withLock { session }
        current?.append(data, keyframe: keyframe)
    }

    func stop() {
        let previous: Session? = stateLock.withLock {
            lastLaunch = nil
            let old = session
            session = nil
            return old
        }
        guard let previous else { return }
        previous.cancel()
        decodeQueue.async { previous.close() }
    }

    private func launchSession(_ launch: LaunchConfig) {
        let next = Session(
            decodeQueue: decodeQueue,
            endpointProvider: launch.endpointProvider,
            controlPort: launch.controlPort,
            videoPort: launch.videoPort,
            fpsPreset: launch.fpsPreset,
            qualityPreset: launch.qualityPreset,
            scale: launch.scale,
            vertical: launch.vertical,
            autoReconnect: launch.autoReconnect,
            onState: launch.onState,
            onLog: launch.onLog,
            onDisplay: launch.onDisplay,
            requestKeyframe: launch.requestKeyframe
        )
        let (overlay, configuration, replaced): (CGImage?, ANTBMSCardConfiguration, Session?) = stateLock.withLock {
            let old = session
            session = next
            return (bmsImage, bmsConfiguration, old)
        }
        if let replaced {
            replaced.cancel()
            decodeQueue.async { replaced.close() }
        }
        next.setBMSOverlay(overlay, configuration: configuration)
        next.start()
    }

    private final class Session: @unchecked Sendable {
        let decodeQueue: DispatchQueue
        let endpointProvider: () -> (local: String, target: String)
        let controlPort: UInt16
        let videoPort: UInt16
        let fpsPreset: YadeaFPSPreset
        let qualityPreset: YadeaQualityPreset
        let scale: Double
        let vertical: Double
        let autoReconnect: Bool
        let onState: (String) -> Void
        let onLog: (String) -> Void
        let onDisplay: ((YadeaDisplay) -> Void)?
        let requestKeyframe: () -> Void

        // Shared handoff state protected by `lock` (held for microseconds only).
        private let lock = NSLock()
        private var cancelled = false
        private var hasEnded = false
        private var acceptingFrames = true
        private var queued = 0
        private var skipping = false
        private var decoded: CVPixelBuffer?
        private var decodeError: Error?
        private var activeConnection: YadeaConnection?
        private var latestFrame: CVPixelBuffer?
        private var latestFrameID: UInt64 = 0
        private var bmsImage: CGImage?
        private var bmsConfiguration = ANTBMSCardConfiguration()
        private var bmsRevision: UInt64 = 0
        private var retrySignal: UInt64 = 0
        private var forceReconnectRequested = false

        // Decode-queue-only state.
        private var decoder: TailingH264Decoder?
        private var parameters = VideoParameterSets(codec: .h264)
        private var waitingForIDR = true
        private var lastCodecFailure = -Double.infinity
        private var consecutiveCodecFailures = 0

        // Sender-thread-only state.
        private let canvas = InstrumentVideoCanvas()
        private var appliedBMSRevision: UInt64 = 0
        private var lastEncodedFrameID: UInt64 = 0
        private var lastTransientUDPLog = -Double.infinity
        private var status = ""

        private static let stableSeconds: TimeInterval = 10
        private static let healthCheckInterval: TimeInterval = 0.2

        init(decodeQueue: DispatchQueue,
             endpointProvider: @escaping () -> (local: String, target: String),
             controlPort: UInt16, videoPort: UInt16,
             fpsPreset: YadeaFPSPreset, qualityPreset: YadeaQualityPreset,
             scale: Double, vertical: Double, autoReconnect: Bool,
             onState: @escaping (String) -> Void,
             onLog: @escaping (String) -> Void,
             onDisplay: ((YadeaDisplay) -> Void)?,
             requestKeyframe: @escaping () -> Void) {
            self.decodeQueue = decodeQueue
            self.endpointProvider = endpointProvider
            self.controlPort = controlPort
            self.videoPort = videoPort
            self.fpsPreset = fpsPreset
            self.qualityPreset = qualityPreset
            self.scale = scale
            self.vertical = vertical
            self.autoReconnect = autoReconnect
            self.onState = onState
            self.onLog = onLog
            self.onDisplay = onDisplay
            self.requestKeyframe = requestKeyframe
        }

        func setBMSOverlay(_ image: CGImage?, configuration: ANTBMSCardConfiguration) {
            lock.withLock {
                bmsImage = image
                bmsConfiguration = configuration
                bmsRevision &+= 1
            }
        }

        /// Wakes any retry backoff immediately or forces a fresh reconnect if currently stuck.
        /// Returns false if this session has already exited its worker loop.
        func triggerRetryNow() -> Bool {
            let (handled, connection): (Bool, YadeaConnection?) = lock.withLock {
                guard !cancelled, !hasEnded else { return (false, nil) }
                retrySignal &+= 1
                forceReconnectRequested = true
                return (true, activeConnection)
            }
            if handled {
                onLog(CWL("已手动触发雅迪仪表立即重连"))
                connection?.close()
            }
            return handled
        }

        func start() {
            report(CWL("正在连接雅迪仪表…"))
            DispatchQueue.global(qos: .userInitiated).async { [self] in
                var retryAttempt = 0

                while active {
                    let endpoint = endpointProvider()
                    let connection = YadeaConnection(log: onLog)
                    let registered = lock.withLock { () -> Bool in
                        guard !cancelled else { return false }
                        activeConnection = connection
                        forceReconnectRequested = false
                        return true
                    }
                    guard registered else {
                        connection.close()
                        break
                    }

                    var connected = false
                    var connectedAt: TimeInterval = 0
                    var failure: Error?
                    do {
                        let display = try connection.start(local: endpoint.local, target: endpoint.target,
                                                           tcpPort: controlPort, udpPort: videoPort)
                        connected = true
                        connectedAt = ProcessInfo.processInfo.systemUptime
                        guard active else { break }

                        if let onDisplay, display.negotiated {
                            DispatchQueue.main.async { onDisplay(display) }
                        }

                        // Ensure the first frame after (re)connect encodes immediately.
                        lastEncodedFrameID = 0
                        if lock.withLock({ latestFrame == nil }) {
                            requestKeyframe()
                        }

                        let bounds = CGRect(x: 0, y: 0, width: display.width, height: display.height)
                        canvas.framing = InstrumentVideoCanvas.VideoFraming(
                            fill: true, scale: CGFloat(scale), vertical: CGFloat(vertical))
                        let qualities = qualityPreset.qualities.map { CGFloat($0) }
                        let byteTarget = min(YadeaProtocol.imageHardLimit, qualityPreset.targetBytes)
                        let effectiveFPS = max(1, fpsPreset.resolvedFPS(dashboardMaxFPS: display.fps))
                        let frameInterval = 1.0 / Double(effectiveFPS)

                        report(CWL("仪表已连接 · {1}×{2} @ {3} FPS，等待 CarPlay 画面…",
                                   [String(display.width), String(display.height), String(effectiveFPS)]))
                        onLog(CWL("雅迪 JPEG 转码使用 CPU，锁屏后继续更新画面（单帧上限 {1} KiB）",
                                  [String(byteTarget / 1024)]))

                        var nextFrame: TimeInterval?
                        var lastHealthCheck = ProcessInfo.processInfo.systemUptime
                        var statsStarted = lastHealthCheck
                        var sentFrames = 0
                        var droppedFrames = 0
                        var totalBytes = 0
                        var maxBytes = 0
                        var congestionUntil: TimeInterval = 0
                        var lastCongestionLog = -Double.infinity

                        while active {
                            let shouldContinue = try autoreleasepool { () throws -> Bool in
                                let now = ProcessInfo.processInfo.systemUptime
                                if now - lastHealthCheck >= Self.healthCheckInterval {
                                    try connection.checkHealth()
                                    lastHealthCheck = now
                                }
                                if retryAttempt > 0, now - connectedAt >= Self.stableSeconds {
                                    retryAttempt = 0
                                }

                                let snapshot = lock.withLock {
                                    (frame: latestFrame, frameID: latestFrameID,
                                     bms: bmsImage, bmsConfig: bmsConfiguration, bmsRev: bmsRevision)
                                }
                                guard let frame = snapshot.frame else {
                                    Thread.sleep(forTimeInterval: 0.025)
                                    return true
                                }

                                let congested = now < congestionUntil
                                let effectiveInterval = congested ? frameInterval * 2 : frameInterval
                                let targetTime = nextFrame ?? now
                                let remaining = targetTime - now
                                if remaining > 0 {
                                    Thread.sleep(forTimeInterval: min(remaining, 0.015))
                                    return true
                                }
                                var upcoming = targetTime + effectiveInterval
                                if upcoming < now - effectiveInterval {
                                    upcoming = now
                                }
                                nextFrame = upcoming
                                guard active else { return false }

                                var bmsChanged = false
                                if snapshot.bmsRev != appliedBMSRevision {
                                    canvas.setBMSOverlay(snapshot.bms, configuration: snapshot.bmsConfig)
                                    appliedBMSRevision = snapshot.bmsRev
                                    bmsChanged = true
                                }
                                let needsRefresh = snapshot.frameID != lastEncodedFrameID || bmsChanged
                                let byteLimit = congested ? min(byteTarget, 56 * 1_024) : byteTarget
                                guard let jpeg = canvas.boundedJPEG(frame, in: bounds, refresh: needsRefresh,
                                                                    byteLimit: byteLimit,
                                                                    qualities: qualities) else {
                                    droppedFrames += 1
                                    return true
                                }
                                lastEncodedFrameID = snapshot.frameID

                                do {
                                    try connection.sendJPEG(jpeg,
                                                            pacingBatch: qualityPreset.pacingBatch,
                                                            pacingDelayMicros: qualityPreset.pacingDelayMicros)
                                    sentFrames += 1
                                    totalBytes += jpeg.count
                                    maxBytes = max(maxBytes, jpeg.count)
                                    if congestionUntil > 0, now >= congestionUntil {
                                        congestionUntil = 0
                                        onLog(CWL("雅迪 Wi-Fi 已恢复，回到正常码率和帧率"))
                                    }
                                    report(CWL("正在投屏 · {1}×{2} · JPEG · {3} FPS · {4}",
                                               [String(display.width), String(display.height),
                                                String(effectiveFPS), qualityPreset.title]))
                                } catch let error as NinebotSocketError where error.isTransient {
                                    droppedFrames += 1
                                    let t = ProcessInfo.processInfo.systemUptime
                                    // Like the Ninebot JPEG path, back off instead of hammering a
                                    // Wi-Fi link that is already dropping datagrams.
                                    congestionUntil = max(congestionUntil, t + 3)
                                    if t - lastTransientUDPLog >= 5 {
                                        lastTransientUDPLog = t
                                        onLog(CWL("雅迪 Wi-Fi 拥塞，临时降到 {1} FPS / {2} KiB：{3}",
                                                  [String(max(2, effectiveFPS / 2)),
                                                   String(min(byteTarget, 56 * 1_024) / 1_024),
                                                   error.localizedDescription]))
                                    }
                                }

                                let elapsed = ProcessInfo.processInfo.systemUptime - statsStarted
                                if elapsed >= 5, sentFrames > 0 {
                                    let fps = Double(sentFrames) / elapsed
                                    let avgKB = Double(totalBytes) / Double(sentFrames) / 1024.0
                                    let maxKB = Double(maxBytes) / 1024.0
                                    onLog(String(format: CWL("雅迪窗口 %.1f 秒：发送 %.1f FPS，JPEG 平均 %.1f / 最大 %.1f KiB，跳过 %d 帧"),
                                                 elapsed, fps, avgKB, maxKB, droppedFrames))
                                    statsStarted = ProcessInfo.processInfo.systemUptime
                                    sentFrames = 0; droppedFrames = 0; totalBytes = 0; maxBytes = 0
                                }
                                return true
                            }
                            if !shouldContinue { break }
                        }
                    } catch {
                        failure = error
                    }

                    let manualReconnect = lock.withLock { () -> Bool in
                        if activeConnection === connection { activeConnection = nil }
                        let forced = forceReconnectRequested
                        forceReconnectRequested = false
                        return forced
                    }
                    if connected && !manualReconnect {
                        connection.finish()
                    } else {
                        connection.close()
                    }

                    guard active else { break }
                    if manualReconnect {
                        retryAttempt = 0
                        report(CWL("正在重新连接雅迪仪表…"))
                        continue
                    }
                    guard let error = failure else { break }
                    guard autoReconnect else {
                        onLog(CWL("雅迪连接中断（{1}），已按设置停止自动重连", [error.localizedDescription]))
                        report(CWL("雅迪投屏已停止，可点「立即重连仪表」重试：{1}", [error.localizedDescription]))
                        break
                    }

                    let now = ProcessInfo.processInfo.systemUptime
                    if connected, now - connectedAt >= Self.stableSeconds {
                        retryAttempt = 0
                    }
                    retryAttempt += 1
                    let delay: Int = retryAttempt <= 1 ? 1 : retryAttempt == 2 ? 2 : retryAttempt == 3 ? 4 : 5
                    if retryAttempt <= 3 || retryAttempt % 6 == 0 {
                        onLog(CWL("雅迪连接中断（{1}），{2} 秒后重试（第 {3} 次）",
                                  [error.localizedDescription, String(delay), String(retryAttempt)]))
                    }
                    report(CWL("雅迪连接中断，{1} 秒后自动重连（第 {2} 次）",
                               [String(delay), String(retryAttempt)]))

                    let signalBeforeSleep = lock.withLock { retrySignal }
                    let sleepResult = sleepInterruptible(TimeInterval(delay), retrySignal: signalBeforeSleep)
                    if sleepResult == .cancelled { break }
                    if sleepResult == .manualRetry {
                        retryAttempt = 0
                        report(CWL("正在重新连接雅迪仪表…"))
                    } else {
                        report(CWL("正在重连雅迪仪表（第 {1} 次）…", [String(retryAttempt)]))
                    }
                }

                lock.withLock { hasEnded = true }
                decodeQueue.async { [self] in close() }
            }
        }

        private enum SleepOutcome { case elapsed, manualRetry, cancelled }

        private func sleepInterruptible(_ duration: TimeInterval, retrySignal initialSignal: UInt64) -> SleepOutcome {
            let deadline = ProcessInfo.processInfo.systemUptime + duration
            while true {
                let (isCancelled, signal) = lock.withLock { (cancelled, retrySignal) }
                if isCancelled { return .cancelled }
                if signal != initialSignal { return .manualRetry }
                let remaining = deadline - ProcessInfo.processInfo.systemUptime
                if remaining <= 0 { return .elapsed }
                Thread.sleep(forTimeInterval: min(remaining, 0.025))
            }
        }

        private var active: Bool { lock.withLock { !cancelled } }

        func cancel() {
            let connection: YadeaConnection? = lock.withLock {
                cancelled = true
                return activeConnection
            }
            connection?.requestStop()
        }

        func append(_ data: Data, keyframe: Bool) {
            let (accepted, needsKeyframe) = lock.withLock {
                guard !cancelled, acceptingFrames else { return (false, false) }
                if queued >= 6 {
                    let request = !skipping
                    skipping = true
                    return (false, request)
                }
                guard !skipping || keyframe else { return (false, false) }
                skipping = false
                queued += 1
                return (true, false)
            }
            if needsKeyframe { requestKeyframe() }
            guard accepted else { return }
            decodeQueue.async { [self] in
                defer { lock.withLock { queued -= 1 } }
                guard lock.withLock({ !cancelled && acceptingFrames }) else { return }
                decode(data, keyframe: keyframe)
            }
        }

        private func decode(_ data: Data, keyframe: Bool) {
            autoreleasepool {
                do {
                    var picture: [Data] = []
                    for unit in try AnnexB.units(in: data) {
                        if VideoCodec.h264.parameterSet(unit) != nil {
                            if parameters.absorb(unit) { waitingForIDR = true }
                        } else {
                            picture.append(unit)
                        }
                    }
                    if waitingForIDR {
                        guard parameters.isComplete, keyframe, !picture.isEmpty else { return }
                        // Immediately recover on the first IDR after a lock-screen invalidation (-12903);
                        // only throttle if consecutive rebuild attempts keep failing.
                        if consecutiveCodecFailures >= 2,
                           ProcessInfo.processInfo.systemUptime - lastCodecFailure < 0.5 {
                            requestKeyframe()
                            return
                        }
                        decoder?.invalidate()
                        decoder = try TailingH264Decoder(configuration: parameters.decoderConfigurationRecord(),
                            output: { [weak self] image in
                                guard let self else { return }
                                self.lock.withLock { self.decoded = image }
                            }, failure: { [weak self] error in
                                guard let self else { return }
                                self.lock.withLock { self.decodeError = error }
                            })
                        waitingForIDR = false
                    }
                    guard let decoder, !picture.isEmpty else { return }
                    try decoder.decode(AnnexB.lengthPrefixed(picture),
                        presentationTimeMicroseconds: Int64(ProcessInfo.processInfo.systemUptime * 1_000_000),
                        isKeyframe: keyframe)
                    decoder.waitForFrames()
                    let (image, error) = lock.withLock {
                        defer { decoded = nil; decodeError = nil }
                        return (decoded, decodeError)
                    }
                    if let error { throw error }
                    if let image {
                        consecutiveCodecFailures = 0
                        lock.withLock {
                            latestFrame = image
                            latestFrameID &+= 1
                        }
                    }
                } catch {
                    consecutiveCodecFailures += 1
                    decoder?.invalidate()
                    decoder = nil
                    lock.withLock { decoded = nil; decodeError = nil }
                    waitingForIDR = true
                    let now = ProcessInfo.processInfo.systemUptime
                    if now - lastCodecFailure > 4 {
                        onLog(CWL("雅迪解码恢复：{1}", [error.localizedDescription]))
                    }
                    lastCodecFailure = now
                    requestKeyframe()
                }
            }
        }

        private func report(_ message: String) {
            guard active, message != status else { return }
            status = message
            DispatchQueue.main.async { [weak self] in
                guard let self, self.active else { return }
                self.onState(message)
            }
        }

        func close() {
            let connection: YadeaConnection? = lock.withLock {
                acceptingFrames = false
                latestFrame = nil
                return activeConnection
            }
            connection?.requestStop()
            decoder?.invalidate()
            decoder = nil
        }
    }
}
