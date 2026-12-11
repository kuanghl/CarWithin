import Foundation

/// App-wide diagnostic log store backed by `Documents/Diagnostics`.
/// Keeps a short rolling log and retains more history in Debug Mode. Excluded from backups.
enum LocalDiagnosticLog {
    private static let store = DiagnosticLogStore(
        directory: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Diagnostics", isDirectory: true),
        keepsBasicLog: true
    )

    static var isDebugModeEnabled: Bool {
        get { store.isDebugModeEnabled }
        set { store.isDebugModeEnabled = newValue }
    }

    static func append(_ line: String, completion: (() -> Void)? = nil) {
        store.append(line, completion: completion)
    }

    /// Recent lines for the in-app diagnostic card, oldest first.
    static func recentLines(limit: Int = 120) -> [String] {
        guard limit > 0 else { return [] }
        let maxReadBytes = 64 * 1024
        var lines: [String] = []
        for file in store.listFiles().reversed() {
            guard let handle = try? FileHandle(forReadingFrom: file.url) else { continue }
            defer { try? handle.close() }
            let size = (try? handle.seekToEnd()) ?? 0
            guard size > 0 else { continue }
            let offset = size > UInt64(maxReadBytes) ? size - UInt64(maxReadBytes) : 0
            try? handle.seek(toOffset: offset)
            guard let data = try? handle.readToEnd(), !data.isEmpty else { continue }
            var text = String(decoding: data, as: UTF8.self)
            if offset > 0, let firstNewline = text.firstIndex(of: "\n") {
                text = String(text[text.index(after: firstNewline)...])
            }
            lines += text.split(whereSeparator: \.isNewline).map(String.init)
        }
        return Array(lines.suffix(limit))
    }

    static func storageSummary() -> DiagnosticLogStore.StorageSummary {
        store.storageSummary()
    }

    static func listFiles() -> [DiagnosticLogStore.LogFile] {
        store.listFiles()
    }

    static func readPreview(of fileURL: URL, completion: @escaping (DiagnosticLogStore.ContentPreview?) -> Void) {
        store.readPreview(of: fileURL, completion: completion)
    }

    static func export(_ completion: @escaping (URL?) -> Void) {
        store.exportForSharing(completion: completion)
    }

    static func exportTransientLines(_ lines: [String], completion: @escaping (URL?) -> Void) {
        store.exportTransientLines(lines, completion: completion)
    }

    static func clear(_ completion: (() -> Void)? = nil) {
        store.clear(completion: completion)
    }
}
