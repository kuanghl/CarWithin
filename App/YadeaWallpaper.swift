import Foundation
import Network
import PhotosUI
import UIKit

/// 雅迪仪表壁纸上传（TCP 8880）。
/// 流程：START → 仪表回报画布 → 参数确认 → 1434 字节分片逐块应答 → END 确认生效。
/// 支持 JPEG（格式 2）与杰理 LVGL RLE（格式 3）。
enum YadeaWallpaperCommand {
    static let startRequest: UInt8 = 0x10
    static let paramRequest: UInt8 = 0x11
    static let dataRequest: UInt8 = 0x12
    static let endRequest: UInt8 = 0x13
    static let heartbeat: UInt8 = 0x1F
    static let startResponse: UInt8 = 0x20
    static let paramResponse: UInt8 = 0x21
    static let endResponse: UInt8 = 0x23
    static let dataResponse: UInt8 = 0x24
    static let negativeResponse: UInt8 = 0xF1
}

struct YadeaWallpaperUploadResult {
    let width: Int
    let height: Int
    let imageBytes: Int
}

/// 供雅迪连接卡片调用的上传入口；全部工作在后台线程完成。
enum YadeaWallpaperUploader {
    static func upload(imageData: Data, address: String,
                       onStatus: @escaping (String) -> Void,
                       onLog: @escaping (String) -> Void,
                       completion: @escaping (Result<YadeaWallpaperUploadResult, Error>) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let session = YadeaWallpaperSession(address: address, onStatus: onStatus, onLog: onLog)
            let result = Result { try session.run(source: imageData) }
            DispatchQueue.main.async { completion(result) }
        }
    }
}

final class YadeaWallpaperSession {
    private let address: String
    private let onStatus: (String) -> Void
    private let onLog: (String) -> Void
    private let connection: YadeaWallpaperConnection
    private let heartbeatQueue = DispatchQueue(label: "CarWithin.yadea.wallpaper.heartbeat")
    private var heartbeatStopped = false

    init(address: String, onStatus: @escaping (String) -> Void, onLog: @escaping (String) -> Void) {
        self.address = address
        self.onStatus = onStatus
        self.onLog = onLog
        connection = YadeaWallpaperConnection(host: address, port: YadeaWallpaperWire.wallpaperPort)
    }

    func run(source: Data) throws -> YadeaWallpaperUploadResult {
        onStatus(CWL("正在连接仪表壁纸服务"))
        try connection.connect(timeout: 4)
        guard !heartbeatStopped else { throw YadeaWallpaperError.connectionFailed(CWL("已取消")) }

        onStatus(CWL("正在读取仪表壁纸参数"))
        try connection.send(YadeaWallpaperWire.wallpaperFrame(inner: YadeaWallpaperWire.wallpaperInner(
            cmd: YadeaWallpaperCommand.startRequest, payload: YadeaWallpaperWire.wallpaperStartPayload)))
        startHeartbeat()

        let start = try awaitResponse(YadeaWallpaperCommand.startResponse)
        guard let display = YadeaWallpaperWire.parseWallpaperDisplay(start.data) else {
            throw YadeaWallpaperError.invalidDisplay
        }
        onLog(CWL("壁纸：仪表要求 {1}×{2}，格式={3}",
            [String(display.width), String(display.height), String(display.type)]))
        onStatus(CWL("正在转换 {1}×{2} 图片", [String(display.width), String(display.height)]))
        let image = try YadeaWallpaperImage.scale(source, width: display.width, height: display.height)
        let encoded: Data
        switch display.type {
        case 2:
            encoded = try YadeaWallpaperImage.jpegData(image)
        case 3:
            encoded = Data(try YadeaJieLiImage.encode(image))
        default:
            throw YadeaWallpaperError.unsupportedFormat(display.type)
        }
        onLog(CWL("壁纸：格式 {1}，转换后 {2} 字节", [String(display.type), String(encoded.count)]))
        let bytes = [UInt8](encoded)

        try connection.send(YadeaWallpaperWire.wallpaperFrame(inner: YadeaWallpaperWire.wallpaperInner(
            cmd: YadeaWallpaperCommand.paramRequest,
            payload: YadeaWallpaperWire.uint32BE(bytes.count) + YadeaWallpaperWire.wallpaperParamReserved)))
        let param = try awaitResponse(YadeaWallpaperCommand.paramResponse)
        guard let confirmed = YadeaWallpaperWire.readUInt32BE(param.data, 0), confirmed == bytes.count else {
            throw YadeaWallpaperError.lengthMismatch
        }

        let chunks = Int(ceil(Double(bytes.count) / Double(YadeaWallpaperWire.packetSize)))
        var offset = 0
        var index = 0
        while offset < bytes.count {
            let length = min(YadeaWallpaperWire.packetSize, bytes.count - offset)
            var payload = YadeaWallpaperWire.wallpaperChunkPayload(image: bytes, offset: offset, length: length)
            payload.append(contentsOf: bytes[offset..<(offset + length)])
            try connection.send(YadeaWallpaperWire.wallpaperFrame(inner: YadeaWallpaperWire.wallpaperInner(
                cmd: YadeaWallpaperCommand.dataRequest, payload: payload)))
            let ack = try awaitResponse(YadeaWallpaperCommand.dataResponse)
            guard ack.data.first == 0 else {
                throw YadeaWallpaperError.negativeResponse(ack.data.first ?? 0xFF)
            }
            index += 1
            offset += length
            let percent = (index * 100) / chunks
            if percent == 100 || index == 1 || percent % 10 == 0 {
                onStatus(CWL("正在上传壁纸 {1}%", [String(percent)]))
            }
        }

        onStatus(CWL("仪表确认壁纸 100%"))
        try connection.send(YadeaWallpaperWire.wallpaperFrame(inner: YadeaWallpaperWire.wallpaperInner(
            cmd: YadeaWallpaperCommand.endRequest, payload: YadeaWallpaperWire.wallpaperEndSuccessPayload)))
        let end = try awaitResponse(YadeaWallpaperCommand.endResponse)
        guard let first = end.data.first, first & 3 != 0 else {
            throw YadeaWallpaperError.connectionFailed(CWL("仪表未确认壁纸生效"))
        }
        stopHeartbeat()
        connection.close()
        onStatus(CWL("壁纸设置成功"))
        return YadeaWallpaperUploadResult(width: display.width, height: display.height, imageBytes: bytes.count)
    }

    /// 逐帧等待期望命令；心跳与未知命令按原实现忽略。
    private func awaitResponse(_ expected: UInt8) throws -> YadeaWallpaperWire.WallpaperInnerFrame {
        try connection.receiveInner(expected: expected, timeout: 15, log: onLog)
    }

    private func startHeartbeat() {
        heartbeatQueue.async { [weak self] in
            guard let self else { return }
            while !self.heartbeatStopped {
                Thread.sleep(forTimeInterval: 1)
                if self.heartbeatStopped { break }
                do { try self.connection.sendHeartbeat() } catch { break }
            }
        }
    }

    private func stopHeartbeat() {
        heartbeatStopped = true
    }
}

/// 壁纸图片处理：等比缩放到画布尺寸 + JPEG 限幅（128 KiB，质量 100→5 步进 5）。
enum YadeaWallpaperImage {
    static let byteLimit = 128 * 1024

    static func scale(_ source: Data, width: Int, height: Int) throws -> UIImage {
        guard let image = UIImage(data: source) else { throw YadeaWallpaperError.invalidDisplay }
        let size = CGSize(width: width, height: height)
        // 固定 1x：仪表按像素解析，屏幕 2x/3x 会把 800×480 变成 1600×960。
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let scaled = renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            // 原实现按目标画布直接缩放（可能变形），保持一致。
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return scaled
    }

    static func jpegData(_ image: UIImage) throws -> Data {
        var quality = 100
        while quality >= 5 {
            if let data = image.jpegData(compressionQuality: CGFloat(quality) / 100), data.count <= byteLimit {
                return data
            }
            quality -= 5
        }
        throw YadeaWallpaperError.lengthMismatch
    }
}

/// 杰理 LVGL RLE 图片（格式 3）：RGB565 每行独立 RLE，数据布局与杰理
/// AC82N `ui_show_image_by_id` 的 JL 图像资源一致：
///   u32le alphaOffset=0 | height×u32le 行偏移（相对 RGB RLE 区） | 各行 RLE
/// 不透明壁纸省略 alpha 通道；仪表若要求 alpha，需再补 alpha 表与 RLE 流。
enum YadeaJieLiImage {
    static func encode(_ image: UIImage) throws -> [UInt8] {
        guard let cgImage = image.cgImage else { throw YadeaWallpaperError.invalidDisplay }
        let width = cgImage.width, height = cgImage.height
        guard width > 0, height > 0, width <= 4096, height <= 4096 else {
            throw YadeaWallpaperError.invalidDisplay
        }
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        let info = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        guard let context = CGContext(data: &rgba, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: info) else {
            throw YadeaWallpaperError.invalidDisplay
        }
        // CGContext 原点在左下，翻转让第 0 行对应图片顶部。
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var rows: [[UInt8]] = []
        rows.reserveCapacity(height)
        for y in 0..<height {
            var row = [UInt8](repeating: 0, count: width * 2)
            let base = y * width * 4
            for x in 0..<width {
                let offset = base + x * 4
                let r = UInt16(rgba[offset]) >> 3
                let g = UInt16(rgba[offset + 1]) >> 2
                let b = UInt16(rgba[offset + 2]) >> 3
                let pixel = (r << 11) | (g << 5) | b
                // JL 资源里的 RGB565 按大端存放（AC82N ui_show_image_by_id 会先交换高低字节）。
                row[x * 2] = UInt8((pixel >> 8) & 0xFF)
                row[x * 2 + 1] = UInt8(pixel & 0xFF)
            }
            rows.append(YadeaWallpaperWire.rleCompressRow(row, pixelSize: 2))
        }

        var output: [UInt8] = YadeaWallpaperWire.uint32LE(0)
        var offset = 0
        for row in rows {
            output.append(contentsOf: YadeaWallpaperWire.uint32LE(offset))
            offset += row.count
        }
        for row in rows { output.append(contentsOf: row) }
        return output
    }
}

/// TCP 8880 连接封装：壁纸外层帧的收发与应答匹配。
final class YadeaWallpaperConnection: @unchecked Sendable {
    private let connection: NWConnection
    private let queue = DispatchQueue(label: "CarWithin.yadea.wallpaper")
    private let lock = NSLock()
    private var buffer: [UInt8] = []
    private var fatal: Error?
    private let writeLock = NSLock()

    init(host: String, port: UInt16) {
        connection = NWConnection(host: NWEndpoint.Host(host), port: NWEndpoint.Port(rawValue: port)!, using: .tcp)
        connection.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            if case .failed(let error) = state {
                lock.lock(); fatal = YadeaWallpaperError.connectionFailed(error.localizedDescription); lock.unlock()
            }
        }
    }

    func connect(timeout: TimeInterval) throws {
        let semaphore = DispatchSemaphore(value: 0)
        connection.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                semaphore.signal()
            case .failed(let error):
                self.lock.lock()
                self.fatal = YadeaWallpaperError.connectionFailed(error.localizedDescription)
                self.lock.unlock()
                semaphore.signal()
            case .cancelled:
                self.lock.lock()
                if self.fatal == nil { self.fatal = YadeaWallpaperError.connectionFailed(CWL("连接已取消")) }
                self.lock.unlock()
                semaphore.signal()
            default:
                break
            }
        }
        connection.start(queue: queue)
        if semaphore.wait(timeout: .now() + timeout) == .timedOut {
            throw YadeaWallpaperError.connectionFailed(CWL("连接超时"))
        }
        lock.lock(); let failure = fatal; lock.unlock()
        if let failure { throw failure }
    }

    func send(_ bytes: [UInt8]) throws {
        writeLock.lock()
        defer { writeLock.unlock() }
        let semaphore = DispatchSemaphore(value: 0)
        var sendError: Error?
        connection.send(content: Data(bytes), completion: .contentProcessed { error in
            sendError = error
            semaphore.signal()
        })
        if semaphore.wait(timeout: .now() + 5) == .timedOut {
            throw YadeaWallpaperError.connectionFailed(CWL("壁纸发送超时"))
        }
        if let sendError { throw YadeaWallpaperError.connectionFailed(sendError.localizedDescription) }
        lock.lock(); let failure = fatal; lock.unlock()
        if let failure { throw failure }
    }

    func sendHeartbeat() throws {
        try send(YadeaWallpaperWire.wallpaperFrame(inner: YadeaWallpaperWire.wallpaperInner(
            cmd: YadeaWallpaperCommand.heartbeat, payload: YadeaWallpaperWire.wallpaperHeartbeatPayload())))
    }

    /// 等待期望命令的内层帧；复刻原实现的固件校验和特例。
    func receiveInner(expected: UInt8, timeout: TimeInterval, log: @escaping (String) -> Void)
        throws -> YadeaWallpaperWire.WallpaperInnerFrame {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            lock.lock()
            let parsed = parseOuterFrames(buffer, log: log)
            if parsed.consumedBytes > 0 { buffer.removeFirst(parsed.consumedBytes) }
            lock.unlock()
            for frame in parsed.frames {
                if frame.cmd == YadeaWallpaperCommand.negativeResponse {
                    throw YadeaWallpaperError.negativeResponse(frame.data.first ?? 0)
                }
                if frame.cmd == expected { return frame }
                if frame.cmd != YadeaWallpaperCommand.dataResponse {
                    log(CWL("壁纸：忽略响应 CMD=0x{1}", [String(frame.cmd, radix: 16)]))
                }
            }
            receiveChunk()
            Thread.sleep(forTimeInterval: 0.03)
        }
        throw YadeaWallpaperError.timeout(expected)
    }

    private func receiveChunk() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] content, _, isComplete, error in
            guard let self else { return }
            if let content, !content.isEmpty {
                lock.lock()
                buffer.append(contentsOf: [UInt8](content))
                lock.unlock()
            }
            if error != nil || (isComplete && content == nil) {
                lock.lock()
                if fatal == nil { fatal = YadeaWallpaperError.connectionFailed(error?.localizedDescription ?? CWL("连接已关闭")) }
                lock.unlock()
            }
        }
    }

    /// YD + 0x4C + u32be(inner+3) + inner + checksum + KJ；返回完整帧与消耗字节数。
    private func parseOuterFrames(_ bytes: [UInt8], log: @escaping (String) -> Void)
        -> (frames: [YadeaWallpaperWire.WallpaperInnerFrame], consumedBytes: Int) {
        var frames: [YadeaWallpaperWire.WallpaperInnerFrame] = []
        var index = 0
        var consumed = 0
        while index + 5 + 5 <= bytes.count {
            while index + 1 < bytes.count, !(bytes[index] == 0x59 && bytes[index + 1] == 0x44) { index += 1 }
            guard index + 12 <= bytes.count else { break }
            guard bytes[index + 2] == YadeaWallpaperWire.responseProtocolID,
                  let declared = YadeaWallpaperWire.readUInt32BE(bytes, index + 3),
                  declared >= 3, declared <= 2_097_156 else { index += 1; continue }
            let end = index + declared + 7
            guard end <= bytes.count else { break }
            guard bytes[end - 2] == 0x4B, bytes[end - 1] == 0x4A else { index += 1; continue }
            let inner = Array(bytes[(index + 7)..<(end - 3)])
            guard inner.count >= 5,
                  let dataLength = YadeaWallpaperWire.readUInt32BE(inner, 1),
                  inner.count == dataLength + 5 else { index += 1; continue }
            let stored = Int(bytes[end - 3])
            let expected = (Int(YadeaWallpaperWire.responseProtocolID)
                + bytes[(index + 3)...(index + 6)].reduce(0) { $0 + Int($1) }
                + inner.reduce(0) { $0 + Int($1) }) & 0xFF
            if !Self.checksumAccepted(inner: inner, declared: declared, dataLength: dataLength,
                stored: stored, expected: expected) {
                log(CWL("壁纸帧校验和错误：CMD=0x{1}", [String(inner[0], radix: 16)]))
                index = end
                consumed = end
                continue
            }
            frames.append(YadeaWallpaperWire.WallpaperInnerFrame(cmd: inner[0], data: Array(inner[5...])))
            index = end
            consumed = end
        }
        return (frames, consumed)
    }

    /// 原实现在部分响应上容忍固件校验和偏差，这里保持一致以避免误拒。
    private static func checksumAccepted(inner: [UInt8], declared: Int, dataLength: Int,
                                         stored: Int, expected: Int) -> Bool {
        if stored == expected { return true }
        let cmd = inner[0]
        if cmd == 0x21 && declared == 12 && dataLength == 8 { return true }
        if cmd == 0x21 && declared == 16 && dataLength == 8 && stored == (expected + 2) & 0xFF { return true }
        if cmd == 0x24 && declared == 9 && dataLength == 1 && stored == (expected - 1) & 0xFF { return true }
        if cmd == 0x23 && declared == 9 && dataLength == 1 {
            let headerChecksum = (Int(YadeaWallpaperWire.responseProtocolID)
                + inner.prefix(5).reduce(0) { $0 + Int($1) }) & 0xFF
            if stored == headerChecksum { return true }
        }
        if cmd == 0x23 && declared == 16 && dataLength == 8 && stored == (expected + 2) & 0xFF { return true }
        return false
    }

    func close() {
        connection.stateUpdateHandler = nil
        connection.cancel()
    }
}

enum YadeaWallpaperError: LocalizedError {
    case lengthMismatch, invalidDisplay
    case negativeResponse(UInt8)
    case unsupportedFormat(UInt8)
    case connectionFailed(String)
    case timeout(UInt8)

    var errorDescription: String? {
        switch self {
        case .lengthMismatch: CWL("壁纸帧长度不匹配")
        case .invalidDisplay: CWL("仪表返回的壁纸参数无效")
        case .negativeResponse(let nrc): CWL("仪表否定响应 NRC=0x{1}", [String(nrc, radix: 16)])
        case .unsupportedFormat(let type): CWL("仪表要求格式 {1}，当前版本仅支持 JPEG（格式 2）和杰理 RLE（格式 3）",
            [type == 3 ? "杰理 RLE" : String(type)])
        case .connectionFailed(let detail): CWL("雅迪连接失败：{1}", [detail])
        case .timeout(let cmd): CWL("等待响应 0x{1} 超时", [String(cmd, radix: 16)])
        }
    }
}

/// 雅迪壁纸选择页：从相册选图 → 上传到仪表（TCP 8880）。
final class YadeaWallpaperViewController: UIViewController, PHPickerViewControllerDelegate {
    private let address: String
    private let picker: PHPickerViewController
    private let preview = UIImageView()
    private let status = UILabel()
    private let uploadButton = UIButton(type: .system)
    private var pendingImageData: Data?
    private var uploading = false

    init(address: String) {
        self.address = address
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = 1
        picker = PHPickerViewController(configuration: config)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = CWL("雅迪仪表壁纸")
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: CWL("关闭"), style: .plain,
            target: self, action: #selector(closeTapped))

        preview.contentMode = .scaleAspectFit
        preview.backgroundColor = .secondarySystemBackground
        preview.layer.cornerRadius = 12
        preview.clipsToBounds = true
        preview.translatesAutoresizingMaskIntoConstraints = false

        status.numberOfLines = 0
        status.font = .preferredFont(forTextStyle: .footnote)
        status.textColor = .secondaryLabel
        status.text = CWL("选择一张照片上传为仪表壁纸。背景按仪表画布缩放，建议横图。上传前请先停止投屏。")
        status.translatesAutoresizingMaskIntoConstraints = false

        uploadButton.configuration = .tinted()
        uploadButton.configuration?.title = CWL("上传壁纸")
        uploadButton.configuration?.cornerStyle = .large
        uploadButton.addTarget(self, action: #selector(uploadTapped), for: .touchUpInside)
        uploadButton.translatesAutoresizingMaskIntoConstraints = false

        let pickButton = UIButton(type: .system)
        pickButton.configuration = .filled()
        pickButton.configuration?.title = CWL("从相册选择")
        pickButton.configuration?.cornerStyle = .large
        pickButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.present(self.picker, animated: true)
        }, for: .touchUpInside)
        pickButton.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [preview, pickButton, uploadButton, status])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        uploadButton.isEnabled = false
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            stack.topAnchor.constraint(equalTo: view.layoutMarginsGuide.topAnchor, constant: 8),
            preview.heightAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.6)
        ])
        picker.delegate = self
    }

    @objc private func closeTapped() { dismiss(animated: true) }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard let result = results.first else { return }
        result.itemProvider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
            DispatchQueue.main.async {
                guard let self, let image = object as? UIImage else { return }
                self.preview.image = image
                self.pendingImageData = image.jpegData(compressionQuality: 0.95)
                self.uploadButton.isEnabled = self.pendingImageData != nil
                self.status.text = CWL("已选择图片，点击「上传壁纸」。")
            }
        }
    }

    @objc private func uploadTapped() {
        guard !uploading, let imageData = pendingImageData else { return }
        uploading = true
        uploadButton.isEnabled = false
        YadeaWallpaperUploader.upload(imageData: imageData, address: address, onStatus: { [weak self] message in
            DispatchQueue.main.async { self?.status.text = message }
        }, onLog: { _ in }, completion: { [weak self] result in
            guard let self else { return }
            self.uploading = false
            self.uploadButton.isEnabled = true
            switch result {
            case .success(let value):
                self.status.text = CWL("壁纸设置成功：{1}×{2}，{3} 字节。",
                    [String(value.width), String(value.height), String(value.imageBytes)])
            case .failure(let error):
                self.status.text = CWL("上传失败：{1}", [String(describing: error.localizedDescription)])
            }
        })
    }
}
