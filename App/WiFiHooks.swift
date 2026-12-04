import Foundation

/// Wi-Fi-side adapter for the unified capture log. TCP control frames are kept
/// in full; JPEG frames retain only the first datagram header and a JPEG prefix.
enum WiFiHooks {
    static func tcp(direction: String, data: Data, peer: String, note: String? = nil) {
        guard CaptureLogger.shared.isEnabled else { return }
        CaptureLogger.shared.append(CaptureRecord(
            transport: "wifi", direction: direction, channel: "tcp.control",
            peer: peer, data: data, note: note
        ))
    }

    static func jpegFrame(jpeg: Data, firstDatagram: Data?, sequence: UInt32, peer: String) {
        guard CaptureLogger.shared.isEnabled else { return }
        let prefix = firstDatagram.map { Data($0.prefix(64)) } ?? Data(jpeg.prefix(32))
        var meta: [String: String] = [
            "sequence": String(sequence),
            "jpeg_bytes": String(jpeg.count)
        ]
        if let firstDatagram { meta["datagram_bytes"] = String(firstDatagram.count) }
        CaptureLogger.shared.append(CaptureRecord(
            transport: "wifi", direction: "tx", channel: "udp.jpeg", peer: peer,
            data: prefix, note: "jpeg frame header", meta: meta
        ))
    }

    static func event(_ channel: String, peer: String, note: String? = nil, meta: [String: String] = [:]) {
        guard CaptureLogger.shared.isEnabled else { return }
        CaptureLogger.shared.append(CaptureRecord(
            transport: "wifi", direction: "event", channel: channel,
            peer: peer, note: note, meta: meta
        ))
    }
}
