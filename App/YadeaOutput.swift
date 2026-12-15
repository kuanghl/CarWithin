// SPDX-License-Identifier: GPL-3.0-or-later
import CoreGraphics
import CoreImage
import CoreText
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
        let profile: YadeaInstrumentProfile
        let displayArea: YadeaDisplayArea
        let keyMap: YadeaKeyMap
        let onKey: ((YadeaKeyAction) -> Void)?
        let onConnectionLost: (() -> Void)?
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
               profile: YadeaInstrumentProfile = .fiveInch,
               displayArea: YadeaDisplayArea? = nil,
               keyMap: YadeaKeyMap = YadeaKeyMap(raw: [:]),
               onKey: ((YadeaKeyAction) -> Void)? = nil,
               onConnectionLost: (() -> Void)? = nil,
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
            profile: profile,
            displayArea: displayArea ?? profile.defaultDisplayArea,
            keyMap: keyMap,
            onKey: onKey,
            onConnectionLost: onConnectionLost,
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

    func displayDashboardFrame(_ image: CGImage?, nativeLayout: Bool = false, validUntil: Date? = nil) {
        let current = stateLock.withLock { session }
        current?.setDashboardFrame(image, nativeLayout: nativeLayout, validUntil: validUntil)
    }

    func setCalibrationEnabled(_ enabled: Bool) {
        let current = stateLock.withLock { session }
        current?.setCalibrationEnabled(enabled)
    }

    func setDisplayArea(_ area: YadeaDisplayArea) {
        let current = stateLock.withLock { session }
        current?.setDisplayArea(area)
    }

    func updateFraming(scalePercent: Int, verticalPercent: Int) {
        let current = stateLock.withLock { session }
        current?.updateFraming(scalePercent: scalePercent, verticalPercent: verticalPercent)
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
            profile: launch.profile,
            displayArea: launch.displayArea,
            keyMap: launch.keyMap,
            onKey: launch.onKey,
            onConnectionLost: launch.onConnectionLost,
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
        let profile: YadeaInstrumentProfile
        let keyMap: YadeaKeyMap
        let onKey: ((YadeaKeyAction) -> Void)?
        let onConnectionLost: (() -> Void)?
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
        private var liveScale: Double
        private var liveVertical: Double
        private var displayArea: YadeaDisplayArea
        private var dashboardFrame: CGImage?
        private var dashboardNativeLayout = false
        private var dashboardDeadline: Date?
        private var dashboardRevision: UInt64 = 0
        private var calibrationEnabled = false
        private var calibrationFrame = 0
        private var cacheResetToken: UInt64 = 0
        private var lastActionAt: [String: Double] = [:]

        // Decode-queue-only state.
        private var decoder: TailingH264Decoder?
        private var parameters = VideoParameterSets(codec: .h264)
        private var waitingForIDR = true
        private var lastCodecFailure = -Double.infinity
        private var consecutiveCodecFailures = 0

        // Sender-thread-only state.
        private let canvas = InstrumentVideoCanvas()
        private let dashboardCanvas = InstrumentVideoCanvas()
        private var appliedBMSRevision: UInt64 = 0
        private var lastEncodedFrameID: UInt64 = 0
        private var lastDashboardRevision: UInt64 = 0
        private var lastCalibrationFrame = -1
        private var appliedCacheResetToken: UInt64 = 0
        private var lastTransientUDPLog = -Double.infinity
        private var status = ""

        private static let stableSeconds: TimeInterval = 10
        private static let healthCheckInterval: TimeInterval = 0.2

        init(decodeQueue: DispatchQueue,
             endpointProvider: @escaping () -> (local: String, target: String),
             controlPort: UInt16, videoPort: UInt16,
             fpsPreset: YadeaFPSPreset, qualityPreset: YadeaQualityPreset,
             scale: Double, vertical: Double, autoReconnect: Bool,
             profile: YadeaInstrumentProfile,
             displayArea: YadeaDisplayArea,
             keyMap: YadeaKeyMap,
             onKey: ((YadeaKeyAction) -> Void)?,
             onConnectionLost: (() -> Void)?,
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
            self.profile = profile
            self.keyMap = keyMap
            self.onKey = onKey
            self.onConnectionLost = onConnectionLost
            self.liveScale = scale
            self.liveVertical = vertical
            self.displayArea = displayArea.bounded(for: profile)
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

        func setDashboardFrame(_ image: CGImage?, nativeLayout: Bool, validUntil: Date?) {
            lock.withLock {
                dashboardFrame = image
                dashboardNativeLayout = nativeLayout
                dashboardDeadline = image == nil ? nil : validUntil
                dashboardRevision &+= 1
            }
        }

        func setCalibrationEnabled(_ enabled: Bool) {
            lock.withLock {
                calibrationEnabled = enabled
                calibrationFrame = 0
                cacheResetToken &+= 1
            }
        }

        func setDisplayArea(_ area: YadeaDisplayArea) {
            lock.withLock {
                displayArea = area.bounded(for: profile)
                cacheResetToken &+= 1
            }
        }

        func updateFraming(scalePercent: Int, verticalPercent: Int) {
            lock.withLock {
                liveScale = Double(scalePercent) / 100
                liveVertical = Double(verticalPercent) / 250
                cacheResetToken &+= 1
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
                    connection.onReply = { [weak self] reply in self?.handleIncoming(reply) }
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
                                     bms: bmsImage, bmsConfig: bmsConfiguration, bmsRev: bmsRevision,
                                     dashboard: dashboardFrame, dashboardRev: dashboardRevision,
                                     dashboardDeadline: dashboardDeadline, nativeLayout: dashboardNativeLayout,
                                     calibration: calibrationEnabled, calibrationFrame: calibrationFrame,
                                     area: displayArea, liveScale: liveScale, liveVertical: liveVertical,
                                     resetToken: cacheResetToken)
                                }
                                guard snapshot.calibration || snapshot.dashboard != nil || snapshot.frame != nil else {
                                    Thread.sleep(forTimeInterval: 0.025)
                                    return true
                                }
                                if !snapshot.calibration, snapshot.dashboard != nil,
                                   let deadline = snapshot.dashboardDeadline,
                                   !RideFramePolicy.maySend(until: deadline, now: Date()) {
                                    Thread.sleep(forTimeInterval: 0.02)
                                    return true
                                }

                                if snapshot.resetToken != appliedCacheResetToken {
                                    appliedCacheResetToken = snapshot.resetToken
                                    lastEncodedFrameID = 0
                                    lastDashboardRevision = 0
                                    lastCalibrationFrame = -1
                                    canvas.discardRenderCaches()
                                    dashboardCanvas.discardRenderCaches()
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

                                let boundsSize = bounds.size
                                let fullBounds = CGRect(origin: .zero, size: boundsSize)
                                let area = snapshot.area.viewport(profile: profile, width: display.width, height: display.height)
                                let legacyFiveInch = display.width == 800 && (display.height == 384 || display.height == 480)
                                let fitInside = snapshot.area != .init() || !legacyFiveInch
                                let carPlayFraming = InstrumentVideoCanvas.VideoFraming(
                                    fill: true, scale: CGFloat(snapshot.liveScale), vertical: CGFloat(snapshot.liveVertical))
                                canvas.framing = carPlayFraming
                                canvas.viewport = area == fullBounds ? nil : area
                                canvas.fitInsideViewport = fitInside

                                var bmsChanged = false
                                if snapshot.bmsRev != appliedBMSRevision {
                                    canvas.setBMSOverlay(snapshot.bms, configuration: snapshot.bmsConfig)
                                    appliedBMSRevision = snapshot.bmsRev
                                    bmsChanged = true
                                }
                                let byteLimit = congested ? min(byteTarget, 56 * 1_024) : byteTarget
                                var jpeg: Data?
                                if snapshot.calibration {
                                    dashboardCanvas.framing = .init()
                                    dashboardCanvas.viewport = nil
                                    dashboardCanvas.fitInsideViewport = false
                                    let frame = snapshot.calibrationFrame
                                    if let image = makeCalibrationImage(width: display.width, height: display.height,
                                                                        maxFps: display.fps, frame: frame) {
                                        jpeg = dashboardCanvas.boundedJPEG(image, in: bounds,
                                                                           refresh: frame != lastCalibrationFrame,
                                                                           byteLimit: byteLimit, qualities: qualities,
                                                                           includeOverlay: false)
                                    }
                                    lastCalibrationFrame = frame
                                } else if let dashboard = snapshot.dashboard {
                                    dashboardCanvas.framing = .init(fill: true, scale: 1, vertical: 0)
                                    dashboardCanvas.viewport = area == fullBounds ? nil : area
                                    dashboardCanvas.fitInsideViewport = fitInside
                                    let needsRefresh = snapshot.dashboardRev != lastDashboardRevision
                                    let native = snapshot.nativeLayout && dashboard.width == display.width &&
                                        (dashboard.height == display.height ||
                                         (legacyFiveInch && dashboard.height == 480))
                                    if native {
                                        // NavFirst already applied negotiated margins; center-crop/encode
                                        // directly without applying the display-area viewport a second time.
                                        dashboardCanvas.viewport = nil
                                        dashboardCanvas.fitInsideViewport = false
                                        dashboardCanvas.framing = .init()
                                        if dashboard.height != display.height, legacyFiveInch, dashboard.height == 480 {
                                            let offset = (480 - display.height) / 2
                                            let crop = CGRect(x: 0, y: offset, width: display.width, height: display.height)
                                            if let cropped = dashboard.cropping(to: crop) {
                                                jpeg = dashboardCanvas.boundedJPEG(cropped, in: bounds, refresh: needsRefresh,
                                                                                   byteLimit: byteLimit, qualities: qualities,
                                                                                   includeOverlay: false)
                                            }
                                        } else {
                                            jpeg = dashboardCanvas.boundedJPEG(dashboard, in: bounds, refresh: needsRefresh,
                                                                               byteLimit: byteLimit, qualities: qualities,
                                                                               includeOverlay: false)
                                        }
                                    } else {
                                        jpeg = dashboardCanvas.boundedJPEG(dashboard, in: bounds, refresh: needsRefresh,
                                                                           byteLimit: byteLimit, qualities: qualities,
                                                                           includeOverlay: false)
                                    }
                                    lastDashboardRevision = snapshot.dashboardRev
                                    lastEncodedFrameID = snapshot.frameID
                                } else if let frame = snapshot.frame {
                                    let needsRefresh = snapshot.frameID != lastEncodedFrameID || bmsChanged
                                    jpeg = canvas.boundedJPEG(frame, in: bounds, refresh: needsRefresh,
                                                              byteLimit: byteLimit, qualities: qualities)
                                    lastEncodedFrameID = snapshot.frameID
                                }
                                guard let jpeg else {
                                    droppedFrames += 1
                                    return true
                                }

                                do {
                                    try connection.sendJPEG(jpeg,
                                                            pacingBatch: qualityPreset.pacingBatch,
                                                            pacingDelayMicros: qualityPreset.pacingDelayMicros)
                                    if snapshot.calibration {
                                        lock.withLock { calibrationFrame = (calibrationFrame + 1) % 1_000_000 }
                                    }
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

                let wasCancelled = lock.withLock { () -> Bool in hasEnded = true; return cancelled }
                decodeQueue.async { [self] in close() }
                if !wasCancelled {
                    DispatchQueue.main.async { [weak self] in
                        guard let self, self.active else { return }
                        self.onConnectionLost?()
                    }
                }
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

        private var seenTokens: Set<String> = []
        private static let handlebarEnabled = true

        private func handleIncoming(_ reply: YadeaProtocol.Reply) {
            let type = reply.command
            let payload = [UInt8](reply.payload)
            switch type {
            case YadeaProtocol.startResponse:
                return
            case YadeaProtocol.endResponse, 0x25, 0x26:
                if fireKey(type: type, payload: payload) { return }
                let token = YadeaKeyMap.token(type: type, payload: payload, limit: 12)
                if seenTokens.insert(token).inserted { onLog(CWL("仪表上报 {1}（结束／状态／帧率应答）", [token])) }
            default:
                if fireKey(type: type, payload: payload) { return }
                let token = YadeaKeyMap.token(type: type, payload: payload, limit: 12)
                if seenTokens.insert(token).inserted { onLog(CWL("仪表上行 {1}", [token])) }
            }
        }

        @discardableResult
        private func fireKey(type: UInt8, payload: [UInt8]) -> Bool {
            guard Self.handlebarEnabled, let action = keyMap.match(type: type, payload: payload) else { return false }
            let now = ProcessInfo.processInfo.systemUptime
            if now - lastActionAt[action.rawValue, default: -1] < 0.15 { return true }
            lastActionAt[action.rawValue] = now
            onLog(CWL("仪表按键 {1} → {2}", [YadeaKeyMap.token(type: type, payload: payload, limit: 12), action.title]))
            onKey?(action)
            return true
        }

        private func makeCalibrationImage(width: Int, height: Int, maxFps: Int, frame: Int) -> CGImage? {
            guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                    bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
            let w = CGFloat(width), h = CGFloat(height)
            func color(_ rgb: UInt32) -> CGColor {
                CGColor(red: CGFloat((rgb >> 16) & 255) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                        blue: CGFloat(rgb & 255) / 255, alpha: 1)
            }
            let background = color(0x0a0d12), grid = color(0x141b26), border = color(0x253246)
            let cyan = color(0x38bdf8), white = color(0xf8fafc), muted = color(0x94a3b8), green = color(0x10b981)
            func fill(_ rect: CGRect, _ tint: CGColor) { context.setFillColor(tint); context.fill(rect) }
            func line(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, _ tint: CGColor, weight: CGFloat = 1) {
                context.setLineWidth(weight); context.setStrokeColor(tint)
                context.move(to: CGPoint(x: x0, y: y0)); context.addLine(to: CGPoint(x: x1, y: y1)); context.strokePath()
            }
            func text(_ value: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ tint: CGColor,
                      alignment: CGFloat = 0, font: String = "Menlo-Bold") {
                let label = NSAttributedString(string: value, attributes: [
                    NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName(font as CFString, size, nil),
                    NSAttributedString.Key(kCTForegroundColorAttributeName as String): tint
                ])
                let textLine = CTLineCreateWithAttributedString(label as CFAttributedString)
                let textWidth = CGFloat(CTLineGetTypographicBounds(textLine, nil, nil, nil))
                context.saveGState()
                context.translateBy(x: x - textWidth * alignment, y: y)
                context.scaleBy(x: 1, y: -1)
                context.textMatrix = .identity
                context.textPosition = .zero
                CTLineDraw(textLine, context)
                context.restoreGState()
            }
            context.translateBy(x: 0, y: h)
            context.scaleBy(x: 1, y: -1)
            let bounds = CGRect(x: 0, y: 0, width: w, height: h)
            fill(bounds, background)
            for x in stride(from: 32, to: width, by: 32) {
                let px = CGFloat(x); line(px, 16, px, h - 16, grid)
            }
            for y in stride(from: 32, to: height, by: 32) {
                let py = CGFloat(y); line(16, py, w - 16, py, grid)
            }
            line(14, 14, w - 14, 14, border); line(14, 14, 14, h - 14, border)
            line(w - 14, 14, w - 14, h - 14, border); line(14, h - 14, w - 14, h - 14, border)
            for (x, dx) in [(CGFloat(14), CGFloat(1)), (w - 14, -1)] {
                for (y, dy) in [(CGFloat(14), CGFloat(1)), (h - 14, -1)] {
                    line(x, y, x + dx * 16, y, cyan, weight: 2)
                    line(x, y, x, y + dy * 16, cyan, weight: 2)
                }
            }
            line(w / 2, 10, w / 2, 22, cyan); line(10, h / 2, 22, h / 2, cyan)
            line(w - 22, h / 2, w - 10, h / 2, cyan)
            let fit = min(w / 800, h / 384)
            let ox = w / 2 - 400 * fit, oy = h / 2 - 192 * fit
            context.saveGState()
            context.translateBy(x: ox, y: oy)
            context.scaleBy(x: fit, y: fit)
            text("CarWithin", 28, 51, 26, white, font: "Helvetica-Bold")
            text("DISPLAY CALIBRATION", 210, 49, 11, muted)
            text("\(width)×\(height) · \(maxFps) FPS · JPEG", 772, 49, 12, cyan, alignment: 1)
            let swatches: [UInt32] = [0xf8fafc, 0xf59e0b, 0x06b6d4, 0x10b981, 0xef4444, 0x3b82f6]
            for (index, swatch) in swatches.enumerated() {
                fill(CGRect(x: 44 + 42 * CGFloat(index), y: 110, width: 36, height: 52), color(swatch))
            }
            let step: CGFloat = 244 / 12
            for index in 0..<12 {
                fill(CGRect(x: 44 + CGFloat(index) * step, y: 212, width: step, height: 34),
                     CGColor(gray: CGFloat(index) / 11, alpha: 1))
            }
            let radii: [CGFloat] = [74, 52, 26]
            for radius in radii {
                context.setStrokeColor(radius == 52 ? cyan : border); context.setLineWidth(1)
                context.strokeEllipse(in: CGRect(x: 400 - radius, y: 176 - radius, width: radius * 2, height: radius * 2))
            }
            let phase = CGFloat(frame % 40) * .pi / 20 - .pi / 2
            context.setFillColor(cyan)
            context.fillEllipse(in: CGRect(x: 400 + cos(phase) * 63 - 4, y: 176 + sin(phase) * 63 - 4, width: 8, height: 8))
            text("1:1 RATIO", 400, 218, 10, muted, alignment: 0.5)
            text("FRAME SEQ", 45, 311, 11, muted)
            text(String(format: "%06d", frame), 28, 349, 30, white)
            context.setFillColor(frame % 10 < 5 ? green : border)
            context.fillEllipse(in: CGRect(x: 30, y: 303, width: 8, height: 8))
            context.restoreGState()
            return context.makeImage()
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
