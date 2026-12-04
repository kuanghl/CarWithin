import Foundation

/// Process-wide BLE/Wi-Fi capture sink. Records are appended to a bounded
/// JSONL file and exported as one self-describing file for protocol analysis.
final class CaptureLogger {
    static let shared = CaptureLogger()

    private let queue = DispatchQueue(label: "CarWithin.yadea-capture", qos: .utility)
    private let stateLock = NSLock()
    private var enabled = false
    private var recordedCount = 0
    private var recordedBytes = 0
    private let maximumFileBytes = 4 * 1024 * 1024

    private var directory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("YadeaCapture", isDirectory: true)
    }
    private var currentURL: URL { directory.appendingPathComponent("current.jsonl") }
    private var previousURL: URL { directory.appendingPathComponent("previous.jsonl") }

    private init() {}

    var isEnabled: Bool {
        get { stateLock.lock(); defer { stateLock.unlock() }; return enabled }
        set { stateLock.lock(); enabled = newValue; stateLock.unlock() }
    }

    var count: Int {
        stateLock.lock(); defer { stateLock.unlock() }
        return recordedCount
    }

    var summary: String {
        stateLock.lock(); defer { stateLock.unlock() }
        return String(format: "%d 帧 · %.1f KB", recordedCount, Double(recordedBytes) / 1024.0)
    }

    func append(_ record: CaptureRecord) {
        guard isEnabled, let line = record.jsonLine() else { return }
        stateLock.lock()
        recordedCount += 1
        recordedBytes += line.utf8.count + 1
        stateLock.unlock()
        queue.async { self.appendLine(line) }
    }

    func clear() {
        queue.sync {
            try? FileManager.default.removeItem(at: currentURL)
            try? FileManager.default.removeItem(at: previousURL)
        }
        stateLock.lock()
        recordedCount = 0
        recordedBytes = 0
        stateLock.unlock()
    }

    func export() -> URL? {
        var result: URL?
        queue.sync {
            let previous = try? Data(contentsOf: previousURL)
            let current = try? Data(contentsOf: currentURL)
            guard (previous?.isEmpty == false) || (current?.isEmpty == false) else { return }
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyyMMdd-HHmmss"
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("CarWithin-yadea-capture-\(formatter.string(from: Date())).jsonl")
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
            let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
            var data = Data()
            data.append(contentsOf: "# CarWithin Yadea BLE + Wi-Fi capture\n".utf8)
            data.append(contentsOf: "# app_version=\(version) build=\(build) exported=\(formatter.string(from: Date()))\n".utf8)
            data.append(contentsOf: "# format=one JSON object per line; auth key writes are redacted\n".utf8)
            if let previous, !previous.isEmpty { data.append(previous) }
            if let current, !current.isEmpty { data.append(current) }
            do {
                try data.write(to: url, options: .atomic)
                result = url
            } catch {
                result = nil
            }
        }
        return result
    }

    private func appendLine(_ line: String) {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var dir = directory
            try? dir.setResourceValues(values)

            let bytes = Data((line + "\n").utf8)
            if let size = (try? currentURL.resourceValues(forKeys: [.fileSizeKey]))?.fileSize,
               size + bytes.count > maximumFileBytes {
                try? FileManager.default.removeItem(at: previousURL)
                try? FileManager.default.moveItem(at: currentURL, to: previousURL)
            }
            if !FileManager.default.fileExists(atPath: currentURL.path) {
                try bytes.write(to: currentURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            } else {
                let handle = try FileHandle(forWritingTo: currentURL)
                defer { try? handle.close() }
                try handle.seekToEnd()
                try handle.write(contentsOf: bytes)
            }
        } catch {
            // Capture must never disturb BLE/Wi-Fi telemetry.
        }
    }
}
