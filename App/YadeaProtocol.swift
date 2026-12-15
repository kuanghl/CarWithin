// SPDX-License-Identifier: GPL-3.0-or-later
// Adapted from HyperCar YadeaWire.kt & YadeaAp.kt (https://github.com/fw867/hypercar and
// https://github.com/ghhccghk/hypercar, GPL-3.0).
import Foundation
import CoreGraphics


/// 雅迪仪表档位（YadaFlow 移植）：4.3 / 5 / 6 / 7 寸。
enum YadeaInstrumentProfile: Int, CaseIterable {
    case fiveInch = 0, sixInch = 1, sevenInch = 2, fourThreeInch = 3

    static let settingsOrder: [YadeaInstrumentProfile] = [.fourThreeInch, .fiveInch, .sixInch, .sevenInch]
    static let storageKey = "yadeaInstrumentProfile"
    static let visibleHeight: CGFloat = 384
    static let instrumentTop: CGFloat = 60
    static let sideMargin: CGFloat = 28
    static let dialDiameter: CGFloat = 240
    static let sideGap: CGFloat = 30
    static let notchWidth: CGFloat = 88
    static let notchDepth: CGFloat = 66

    var title: String {
        switch self {
        case .fourThreeInch: return CWL("4.3 寸·测试")
        case .fiveInch: return CWL("5 寸")
        case .sixInch: return CWL("6 寸·测试")
        case .sevenInch: return CWL("7 寸·测试")
        }
    }

    var width: Int {
        switch self {
        case .fourThreeInch: return 480
        case .fiveInch: return 800
        case .sixInch: return 960
        case .sevenInch: return 1024
        }
    }

    var height: Int {
        switch self {
        case .fourThreeInch: return 272
        case .fiveInch, .sixInch: return 384
        case .sevenInch: return 448
        }
    }

    var sourceHeight: Int { height }
    var isWide: Bool { self == .sixInch || self == .sevenInch }
    var scale: CGFloat { CGFloat(height) / Self.visibleHeight }
    var logicalWidth: CGFloat { isWide ? CGFloat(width) / scale : 800 }
    var rightEdge: CGFloat { logicalWidth - Self.sideMargin }
    var headerRightEdge: CGFloat { rightEdge - (isWide ? 104 : 0) }
    var topLeftClearance: CGFloat { self == .sixInch ? 8 : self == .sevenInch ? 6 : 0 }
    var dockRightInset: CGFloat { self == .sevenInch ? 36 : 0 }
    var cardWidth: CGFloat { (logicalWidth - 2 * Self.sideMargin - Self.dialDiameter - 2 * Self.sideGap) / 2 }
    var fallback: NavDisplayConfig { NavDisplayConfig(width: width, height: height) }
    var defaultDisplayArea: YadeaDisplayArea { self == .sixInch ? .init(left: 12, right: 12, top: 8, bottom: 8) : .init() }

    static func negotiated(width: Int, height: Int) -> Self? {
        if width == 800, height == 480 { return .fiveInch }
        return allCases.first { $0.width == width && $0.height == height }
    }
}

struct YadeaDisplayArea: Equatable {
    static let minimumContent = 64
    var left = 0
    var right = 0
    var top = 0
    var bottom = 0

    var margins: [Int] { [left, right, top, bottom] }

    func bounded(for profile: YadeaInstrumentProfile) -> Self {
        let left = max(0, min(left, profile.width - Self.minimumContent))
        let top = max(0, min(top, profile.height - Self.minimumContent))
        return .init(left: left, right: max(0, min(right, profile.width - Self.minimumContent - left)),
                     top: top, bottom: max(0, min(bottom, profile.height - Self.minimumContent - top)))
    }

    func viewport(profile: YadeaInstrumentProfile, width: Int, height: Int) -> CGRect {
        guard self != .init() else {
            return CGRect(x: 0, y: 0, width: CGFloat(width), height: CGFloat(height))
        }
        let area = bounded(for: profile)
        let scale = min(CGFloat(width) / CGFloat(profile.width), CGFloat(height) / CGFloat(profile.height))
        let x = (CGFloat(width) - CGFloat(profile.width) * scale) / 2
        let y = (CGFloat(height) - CGFloat(profile.height) * scale) / 2
        return CGRect(x: x + CGFloat(area.left) * scale, y: y + CGFloat(area.top) * scale,
                      width: CGFloat(profile.width - area.left - area.right) * scale,
                      height: CGFloat(profile.height - area.top - area.bottom) * scale)
    }

    static func saved(for profile: YadeaInstrumentProfile, defaults: UserDefaults = .standard) -> Self {
        guard let values = defaults.array(forKey: key(for: profile)) as? [Int], values.count == 4 else {
            return profile.defaultDisplayArea
        }
        return Self(left: values[0], right: values[1], top: values[2], bottom: values[3]).bounded(for: profile)
    }

    func save(for profile: YadeaInstrumentProfile, defaults: UserDefaults = .standard) {
        defaults.set(bounded(for: profile).margins, forKey: Self.key(for: profile))
    }

    private static func key(for profile: YadeaInstrumentProfile) -> String { "yadeaDisplayArea.\(profile.rawValue)" }
}

struct YadeaFraming: Equatable {
    var scalePercent: Int = 100
    var verticalPercent: Int = 0

    static let scaleRange = 60...150
    static let verticalRange = -100...100

    var scaleFactor: CGFloat { CGFloat(scalePercent) / 100 }
    var bias: CGFloat { CGFloat(verticalPercent + 100) / 200 }
}

struct NavDisplayConfig: Equatable {
    var width = 800
    var height = 480
    var imageFormat = 0
    var capabilities = 0
    var maxFps = 10

    var frameIntervalMs: Int { (1_000 + maxFps - 1) / maxFps }
    var summary: String { "\(width)×\(height) · \(maxFps) FPS" }
}

struct YadeaDisplay: Equatable {
    let width: Int
    let height: Int
    let fps: Int
    let negotiated: Bool
    let imageFormat: UInt8?
    let capabilities: UInt8?

    static let fallback = YadeaDisplay(width: 800, height: 480, fps: 10, negotiated: false,
                                       imageFormat: nil, capabilities: nil)
}

struct YadeaAPProfile: Equatable {
    let ssid: String
    let password: String
    let wifiMAC: String
}

/// Wire framing and AP credential helpers for Yadea 5/6/7-inch TFT dashboards.
/// Control channel uses TCP 8888; fragmented JPEG frames are sent over UDP 8889.
enum YadeaProtocol {
    static let defaultAddress = "192.168.7.1"
    static let controlPort: UInt16 = 8888
    static let videoPort: UInt16 = 8889

    static let startResponse: UInt8 = 0x20
    static let endResponse: UInt8 = 0x23
    static let negativeResponse: UInt8 = 0xF1

    static let chunkBytes = 1434
    static let imageHardLimit = 81_920

    private static let imageHeaderBytes = 20
    private static let frameHeaderBytes = 12
    private static let frameOverheadBytes = 15
    private static let lengthOverheadBytes = 8
    private static let maxFrameBytes = 1_048_576 + 7

    private static let magicY: UInt8 = 0x59
    private static let magicD: UInt8 = 0x44
    private static let requestMarker: UInt8 = 0x3C
    private static let responseMarker: UInt8 = 0x4C
    private static let tailK: UInt8 = 0x4B
    private static let tailJ: UInt8 = 0x4A

    static func startup(now: Date = Date(), calendar: Calendar = .current) -> Data {
        var combined = heartbeat(now: now, calendar: calendar)
        combined.append(start())
        return combined
    }

    static func startup(year: Int, month: Int, day: Int, hour: Int, minute: Int, second: Int) -> Data {
        var combined = heartbeat(year: year, month: month, day: day, hour: hour, minute: minute, second: second)
        combined.append(start())
        return combined
    }

    static func start() -> Data {
        var payload = Data(capacity: 8)
        payload.putBE16(UInt16(chunkBytes))
        payload.append(0xF0)
        payload.append(0xFF)
        payload.putBE32(UInt32(chunkBytes))
        return encode(command: 0x10, payload: payload)
    }

    static func heartbeat(now: Date = Date(), calendar: Calendar = .current) -> Data {
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: now)
        return heartbeat(
            year: components.year ?? 2026,
            month: components.month ?? 1,
            day: components.day ?? 1,
            hour: components.hour ?? 0,
            minute: components.minute ?? 0,
            second: components.second ?? 0
        )
    }

    static func heartbeat(year: Int, month: Int, day: Int, hour: Int, minute: Int, second: Int) -> Data {
        var payload = Data(capacity: 8)
        payload.append(UInt8(truncatingIfNeeded: year % 100))
        payload.append(UInt8(truncatingIfNeeded: month))
        payload.append(UInt8(truncatingIfNeeded: day))
        payload.append(UInt8(truncatingIfNeeded: hour))
        payload.append(UInt8(truncatingIfNeeded: minute))
        payload.append(UInt8(truncatingIfNeeded: second))
        payload.append(0xFF)
        payload.append(0xFF)
        return encode(command: 0x1F, payload: payload)
    }

    static func end() -> Data {
        var payload = Data(capacity: 8)
        payload.append(0x02)
        payload.append(contentsOf: repeatElement(UInt8(0xFF), count: 7))
        return encode(command: 0x13, payload: payload)
    }

    /// 0x11 NAV_END: the official app sends this before 0x13 when the user stops navigation.
    /// Payload is undocumented; a dashboard NRC (0xF1) response is logged and ignored.
    static func navEnd() -> Data {
        encode(command: 0x11, payload: Data())
    }

    static func display(from payload: Data) -> YadeaDisplay? {
        guard payload.count >= 8 else { return nil }
        let rawWidth = Int(payload.be16(0))
        let rawHeight = Int(payload.be16(2))
        let imageFormat = payload.byte(4)
        let capabilities = payload.byte(6)
        let rawFPS = Int(payload.byte(7))
        let widthValid = (320...4096).contains(rawWidth)
        let heightValid = (160...2160).contains(rawHeight)
        let fpsValid = (1...30).contains(rawFPS)
        return YadeaDisplay(
            width: widthValid ? rawWidth : YadeaDisplay.fallback.width,
            height: heightValid ? rawHeight : YadeaDisplay.fallback.height,
            fps: fpsValid ? rawFPS : YadeaDisplay.fallback.fps,
            negotiated: widthValid && heightValid && fpsValid,
            imageFormat: imageFormat,
            capabilities: capabilities
        )
    }

    static func forEachImageDatagram(jpeg: Data, sequence: UInt32, capturedAtMs: Int64,
                                     _ send: (Data) throws -> Void) rethrows {
        let crc = imageCRC(jpeg)
        let totalCount = jpeg.count
        var offset = 0
        while offset < totalCount {
            let count = min(chunkBytes, totalCount - offset)
            var payload = Data(capacity: imageHeaderBytes + count)
            payload.append(UInt8(crc & 0xFF))
            payload.append(UInt8((crc >> 8) & 0xFF))
            payload.putBE16(UInt16(count))
            payload.putBE32(sequence)
            payload.putBE32(UInt32(totalCount))
            payload.putBE32(UInt32(offset))
            payload.putBE32(UInt32(truncatingIfNeeded: capturedAtMs))
            let startIndex = jpeg.index(jpeg.startIndex, offsetBy: offset)
            let endIndex = jpeg.index(startIndex, offsetBy: count)
            payload.append(jpeg[startIndex..<endIndex])
            try send(encode(command: 0x12, payload: payload))
            offset += count
        }
    }

    /// Precomputed 256-entry Modbus CRC-16 table (poly 0xA001).
    private static let crc16Table: [UInt16] = (0..<256).map { index in
        var crc = UInt16(index)
        for _ in 0..<8 {
            if (crc & 1) == 1 {
                crc = (crc >> 1) ^ 0xA001
            } else {
                crc >>= 1
            }
        }
        return crc
    }

    /// Modbus CRC-16 (poly 0xA001, init 0xFFFF).
    static func imageCRC(_ data: Data) -> UInt16 {
        data.withUnsafeBytes { raw in
            var crc: UInt16 = 0xFFFF
            for byte in raw {
                crc = (crc >> 8) ^ crc16Table[Int((crc ^ UInt16(byte)) & 0xFF)]
            }
            return crc
        }
    }

    static func encode(command: UInt8, payload: Data) -> Data {
        var frame = Data(capacity: frameOverheadBytes + payload.count)
        frame.append(magicY)
        frame.append(magicD)
        frame.append(requestMarker)
        frame.putBE32(UInt32(payload.count + lengthOverheadBytes))
        frame.append(command)
        frame.putBE32(UInt32(payload.count))
        frame.append(payload)
        let sum: UInt32 = frame.withUnsafeBytes { raw in
            var total: UInt32 = 0
            for index in 2..<raw.count {
                total &+= UInt32(raw[index])
            }
            return total
        }
        frame.append(UInt8(truncatingIfNeeded: sum))
        frame.append(tailK)
        frame.append(tailJ)
        return frame
    }

    struct Reply: Equatable {
        let command: UInt8
        let payload: Data
    }

    /// Streaming parser for Yadea TCP replies. Tolerates split/coalesced reads and peer SUM8 mismatches.
    final class ReplyReader {
        private var buffer = Data()
        private var start = 0

        func append(_ chunk: Data) {
            guard !chunk.isEmpty else { return }
            compactIfNeeded(incoming: chunk.count)
            buffer.append(chunk)
        }

        func poll() -> Reply? {
            let count = buffer.count
            while start < count {
                if buffer[start] != magicY {
                    start += 1
                    continue
                }
                if count - start < frameHeaderBytes {
                    compactIfNeeded(incoming: 0)
                    return nil
                }
                guard buffer[start + 1] == magicD else { start += 1; continue }
                let declared = Int(readBE32(at: start + 3))
                guard declared >= 1, declared <= maxFrameBytes else { start += 1; continue }
                // The instrument counts the inner boundary differently from our encoder:
                // accept both declared+7 and declared+9 when the KJ tail matches.
                let ends = [start + declared + 7, start + declared + 9]
                var matched: Int?
                for end in ends where end >= start + frameHeaderBytes && end <= count {
                    if buffer[end - 2] == tailK && buffer[end - 1] == tailJ { matched = end; break }
                }
                if let end = matched {
                    let payloadBytes = Int(readBE32(at: start + 8))
                    guard payloadBytes >= 0, start + frameHeaderBytes + payloadBytes <= end - 3 else {
                        start += 1
                        continue
                    }
                    let command = buffer[start + 7]
                    let payload = Data(buffer[(start + frameHeaderBytes)..<(start + frameHeaderBytes + payloadBytes)])
                    start = end
                    compactIfNeeded(incoming: 0)
                    return Reply(command: command, payload: payload)
                }
                if ends.contains(where: { $0 > count }) {
                    compactIfNeeded(incoming: 0)
                    return nil
                }
                start += 1
            }
            compactIfNeeded(incoming: 0)
            return nil
        }

        private func readBE32(at offset: Int) -> UInt32 {
            (UInt32(buffer[offset]) << 24)
                | (UInt32(buffer[offset + 1]) << 16)
                | (UInt32(buffer[offset + 2]) << 8)
                | UInt32(buffer[offset + 3])
        }

        private func compactIfNeeded(incoming: Int) {
            if start >= buffer.count {
                buffer.removeAll(keepingCapacity: true)
                start = 0
                return
            }
            if start > 4096 || buffer.count + incoming > maxFrameBytes {
                buffer.removeSubrange(0..<start)
                start = 0
                if buffer.count > maxFrameBytes {
                    buffer.removeFirst(buffer.count - maxFrameBytes)
                }
            }
        }
    }

    /// 0x20 启动响应解析（YadaFlow 兼容）：[0:2] width, [2:4] height, [4] format, [6] capability, [7] rate.
    static func parseNavDisplayConfig(_ data: [UInt8], fallback: NavDisplayConfig = NavDisplayConfig()) -> NavDisplayConfig {
        guard data.count >= 8 else { return fallback }
        let width = Int(data[0]) << 8 | Int(data[1])
        let height = Int(data[2]) << 8 | Int(data[3])
        let format = Int(data[4]) > 2 ? 0 : Int(data[4])
        let capability = Int(data[6])
        let rate = Int(data[7])
        return NavDisplayConfig(
            width: (320...4096).contains(width) ? width : fallback.width,
            height: (160...2160).contains(height) ? height : fallback.height,
            imageFormat: format,
            capabilities: capability,
            maxFps: (1...30).contains(rate) ? rate : 10)
    }

    // MARK: - AP Credential Helpers (YD...ICM)

    static func matchesInstrumentName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 5 else { return false }
        let upper = trimmed.uppercased()
        return upper.hasPrefix("YD") && upper.hasSuffix("ICM")
    }

    /// Scan-mode AP password: "Yadea@" + ("C1" + BSSID bytes 2..5 + last 2 hex chars before "ICM").
    /// Falls back to the raw BSSID when the SSID suffix or BSSID does not match that layout.
    static func passwordFromAP(ssid: String, bssid: String) -> String {
        let trimmedSSID = ssid.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBSSID = bssid.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: ":")
            .uppercased()
        let parts = trimmedBSSID.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        let last2: String = trimmedSSID.count >= 5 ? String(trimmedSSID.dropLast(3).suffix(2)).uppercased() : ""
        if last2.count == 2, last2.allSatisfy(\.isHexDigit),
           parts.count == 6, parts.allSatisfy({ $0.count == 2 && $0.allSatisfy(\.isHexDigit) }) {
            let mac = (["C1"] + Array(parts[1...4]) + [last2]).joined(separator: ":")
            return "Yadea@\(mac)"
        }
        return "Yadea@\(trimmedBSSID)"
    }

    /// BLE-derived AP profile: SSID = "YD" + last 4 BLE MAC bytes + "ICM";
    /// password = "Yadea@" + Wi-Fi MAC with the second byte incremented by 0x82 (mod 256).
    static func profileFromBLEMAC(_ bleMAC: String) -> YadeaAPProfile? {
        let normalized = bleMAC.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: ":")
        let parts = normalized.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 6 else { return nil }
        var bytes: [UInt8] = []
        bytes.reserveCapacity(6)
        for part in parts {
            let token = part.trimmingCharacters(in: .whitespaces)
            guard (1...2).contains(token.count), token.allSatisfy(\.isHexDigit),
                  let value = UInt8(token, radix: 16) else { return nil }
            bytes.append(value)
        }
        var wifiBytes = bytes
        wifiBytes[1] = wifiBytes[1] &+ 0x82
        let wifiMAC = wifiBytes.map { String(format: "%02X", $0) }.joined(separator: ":")
        let suffix = bytes[2...5].map { String(format: "%02X", $0) }.joined()
        let ssid = "YD\(suffix)ICM"
        return YadeaAPProfile(ssid: ssid, password: "Yadea@\(wifiMAC)", wifiMAC: wifiMAC)
    }
}

/// Yadea dashboard target frame rate. `.auto` follows the 0x20 report, clamped to 5–20 FPS.
enum YadeaFPSPreset: String, CaseIterable {
    case auto, fps6, fps8, fps10, fps15, fps20

    var title: String {
        switch self {
        case .auto: return CWL("自动（按仪表上限）")
        case .fps6: return CWL("6 FPS（极稳）")
        case .fps8: return "8 FPS"
        case .fps10: return CWL("10 FPS（标准）")
        case .fps15: return CWL("15 FPS（流畅）")
        case .fps20: return CWL("20 FPS（高刷）")
        }
    }

    func resolvedFPS(dashboardMaxFPS: Int) -> Int {
        switch self {
        case .auto: return dashboardMaxFPS > 0 ? min(max(dashboardMaxFPS, 5), 20) : 10
        case .fps6: return 6
        case .fps8: return 8
        case .fps10: return 10
        case .fps15: return 15
        case .fps20: return 20
        }
    }
}

/// JPEG size target and UDP fragment pacing. Smaller targets survive Wi-Fi jitter better.
enum YadeaQualityPreset: String, CaseIterable {
    case smooth, balanced, clear, high

    var title: String {
        switch self {
        case .smooth: return CWL("流畅（小体积防卡）")
        case .balanced: return CWL("均衡（推荐）")
        case .clear: return CWL("清晰")
        case .high: return CWL("高画质")
        }
    }

    /// Quality ladder, tried high to low until the frame fits the target size.
    var qualities: [Double] {
        switch self {
        case .smooth: return [0.42, 0.32, 0.24, 0.16]
        case .balanced: return [0.50, 0.40, 0.30, 0.22, 0.16]
        case .clear: return [0.62, 0.50, 0.38, 0.26, 0.18]
        case .high: return [0.75, 0.60, 0.45, 0.30]
        }
    }

    var targetBytes: Int {
        switch self {
        case .smooth: return 34_000
        case .balanced: return 48_000
        case .clear: return 80_000
        // The dashboard hard limit is 80 KiB; the higher ladder still starts at 0.75 quality.
        case .high: return YadeaProtocol.imageHardLimit
        }
    }

    /// Fragments sent per burst before a short pause, so the dashboard receive buffer is not flooded.
    var pacingBatch: Int {
        switch self {
        case .smooth: return 2
        case .balanced: return 3
        case .clear: return 4
        case .high: return 4
        }
    }

    var pacingDelayMicros: UInt32 {
        switch self {
        case .smooth: return 700
        case .balanced: return 600
        case .clear: return 450
        case .high: return 350
        }
    }
}
