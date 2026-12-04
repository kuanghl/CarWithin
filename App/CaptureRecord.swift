import Foundation

/// One unified BLE/Wi-Fi capture record. Exported as one JSON object per line.
struct CaptureRecord: Codable {
    let time: String
    let transport: String
    let direction: String
    let channel: String
    let peer: String
    let length: Int
    let hex: String?
    let redacted: Bool
    let note: String?
    let meta: [String: String]

    init(transport: String, direction: String, channel: String, peer: String,
         data: Data? = nil, hex: String? = nil, redacted: Bool = false,
         note: String? = nil, meta: [String: String] = [:]) {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        self.time = formatter.string(from: Date())
        self.transport = transport
        self.direction = direction
        self.channel = channel
        self.peer = peer
        self.length = data?.count ?? (hex.map { $0.count / 2 } ?? 0)
        self.hex = hex ?? data?.map { String(format: "%02X", $0) }.joined()
        self.redacted = redacted
        self.note = note
        self.meta = meta
    }

    func jsonLine() -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(self) else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    static func hexString(_ data: Data) -> String {
        data.map { String(format: "%02X", $0) }.joined()
    }
}
