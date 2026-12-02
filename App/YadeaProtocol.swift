import Foundation

/// Wire format of the Yadea instrument link (白鲨/冠能系列), recovered for
/// interoperability with our own meter from the retired companion APK. All
/// services (navigation mirror, wallpaper, skin) share one outer envelope:
///
///   59 44 | protoID | u32 totalLength(BE) | u8 command | u32 dataLength(BE)
///         | payload[dataLength] | u8 checksum | 4B 4A
///
/// `totalLength` counts from the command byte through the trailer (dataLength + 8).
/// The checksum is the byte sum of everything from the protocol ID through the
/// last payload byte. Requests use 0x3C, responses 0x4C.
enum YadeaProtocol {
    static let sync: [UInt8] = [0x59, 0x44]
    static let requestProtocolID: UInt8 = 0x3C
    static let responseProtocolID: UInt8 = 0x4C
    static let trailer: [UInt8] = [0x4B, 0x4A]

    static let cmdStartRequest: UInt8 = 0x10
    static let cmdStartResponse: UInt8 = 0x20
    static let cmdParamRequest: UInt8 = 0x11
    static let cmdParamResponse: UInt8 = 0x21
    static let cmdDataRequest: UInt8 = 0x12
    static let cmdDataResponse: UInt8 = 0x24
    static let cmdEndRequest: UInt8 = 0x13
    static let cmdEndResponse: UInt8 = 0x23
    static let cmdHeartbeat: UInt8 = 0x1F
    static let cmdNegativeResponse: UInt8 = 0xF1

    /// UDP payload chunk size shared by the mirror and wallpaper services.
    static let packetSize = 1434
    /// JPEG budget of the legacy client: quality steps down from 80 until the
    /// encoded frame fits 240 KiB, with 35 as the floor.
    static let maximumImageBytes = 245_760
    static let fallbackWidth = 960
    static let fallbackHeight = 368
    /// 车机 AP 网段的默认地址（YD…ICM 热点）。
    static let defaultAddress = "192.168.7.1"
    /// 壁纸服务端口（TCP）。
    static let wallpaperPort: UInt16 = 8880

    struct DisplayConfig: Equatable {
        let width: Int
        let height: Int
        let imageFormat: UInt8
        let capabilities: UInt8
        let maxFPS: Int
    }

    struct Frame {
        let command: UInt8
        let data: Data
    }

    // MARK: - Outgoing

    static func frame(command: UInt8, payload: Data = Data(),
                      protocolID: UInt8 = requestProtocolID) -> Data {
        var out = Data(capacity: 15 + payload.count)
        out.append(contentsOf: sync)
        out.append(protocolID)
        appendBE32(UInt32(payload.count + 8), to: &out)
        out.append(command)
        appendBE32(UInt32(payload.count), to: &out)
        out.append(payload)
        var sum = 0
        for byte in out.dropFirst(2) { sum = (sum + Int(byte)) & 0xFF }
        out.append(UInt8(sum))
        out.append(contentsOf: trailer)
        return out
    }

    /// START payload of the navigation mirror: `05 9A F0 FF 00 00 05 9A`.
    static func mirrorStartPayload(packetSize: Int = YadeaProtocol.packetSize) -> Data {
        var payload = Data(repeating: 0xFF, count: 8)
        payload[0] = UInt8((packetSize >> 8) & 0xFF)
        payload[1] = UInt8(packetSize & 0xFF)
        payload[2] = 0xF0
        payload[3] = 0xFF
        appendBE32(UInt32(packetSize), to: &payload, at: 4)
        return payload
    }

    /// Heartbeat carries the current local time; the meter shows it on its idle UI.
    /// Calendar components are already 1-based in Swift (unlike java.util.Calendar).
    static func heartbeatPayload(date: Date = Date()) -> Data {
        let parts = Calendar(identifier: .gregorian)
            .dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        var payload = Data(repeating: 0xFF, count: 8)
        payload[0] = UInt8(truncatingIfNeeded: max(0, (parts.year ?? 2000) - 2000))
        payload[1] = UInt8((parts.month ?? 1) & 0xFF)
        payload[2] = UInt8((parts.day ?? 1) & 0xFF)
        payload[3] = UInt8((parts.hour ?? 0) & 0xFF)
        payload[4] = UInt8((parts.minute ?? 0) & 0xFF)
        payload[5] = UInt8((parts.second ?? 0) & 0xFF)
        return payload
    }

    static let endPayload = Data([0x02, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])

    /// One UDP datagram body for a JPEG slice: CRC over the whole image (LE),
    /// then chunk length and offsets in big endian, mirroring the legacy client.
    static func imageChunkPayload(imageCRC: UInt16, chunkBytes: Int, sequence: UInt32,
                                  totalBytes: Int, offset: Int,
                                  timestampMilliseconds: UInt32) -> Data {
        var payload = Data(capacity: 20)
        payload.append(UInt8(imageCRC & 0xFF))
        payload.append(UInt8(imageCRC >> 8))
        appendBE16(UInt16(chunkBytes), to: &payload)
        appendBE32(sequence, to: &payload)
        appendBE32(UInt32(totalBytes), to: &payload)
        appendBE32(UInt32(offset), to: &payload)
        appendBE32(timestampMilliseconds, to: &payload)
        return payload
    }

    static func crc16Modbus(_ data: Data) -> UInt16 {
        var crc = 0xFFFF
        for byte in data {
            crc ^= Int(byte)
            for _ in 0..<8 {
                crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xA001 : crc >> 1
            }
        }
        return UInt16(crc & 0xFFFF)
    }

    /// JL RLE block compressor used by the instrument's "杰理 RLE" image
    /// format (JieLi `Rle_Decode`): `count | 0x80` + one repeated pixel, or
    /// `count` + raw pixels. `pixelSize` is 1 (alpha) or 2 (RGB565);
    /// runs never cross a row.
    static func rleCompressRow(_ row: [UInt8], pixelSize: Int) -> [UInt8] {
        guard pixelSize > 0, row.count % pixelSize == 0 else { return [] }
        let pixels = row.count / pixelSize
        func same(_ a: Int, _ b: Int) -> Bool {
            let offsetA = a * pixelSize, offsetB = b * pixelSize
            for index in 0..<pixelSize where row[offsetA + index] != row[offsetB + index] { return false }
            return true
        }
        func repeats(from index: Int) -> Int {
            var count = 1
            while index + count < pixels, count < 127, same(index, index + count) { count += 1 }
            return count
        }
        var output: [UInt8] = []
        var index = 0
        while index < pixels {
            let run = repeats(from: index)
            if run >= 16 {
                output.append(UInt8(run) | 0x80)
                output.append(contentsOf: row[(index * pixelSize)..<((index + 1) * pixelSize)])
                index += run
                continue
            }
            let start = index
            var length = 0
            while index < pixels, length < 127 {
                if index + 16 <= pixels {
                    var look = 1
                    while look < 16, same(index, index + look) { look += 1 }
                    if look == 16 { break }
                }
                index += 1
                length += 1
            }
            output.append(UInt8(length))
            output.append(contentsOf: row[(start * pixelSize)..<(index * pixelSize)])
        }
        return output
    }

    // MARK: - Incoming

    /// Incremental TCP parser. It scans for the sync header, validates the
    /// envelope, and tolerates a checksum mismatch like the legacy client.
    struct Parser {
        private var buffer = Data()

        mutating func ingest(_ chunk: Data) {
            buffer.append(chunk)
            if buffer.count > 4 * 1024 * 1024 { buffer.removeFirst(buffer.count - 1024) }
        }

        mutating func frames() -> [Frame] {
            var frames: [Frame] = []
            var bytes = [UInt8](buffer)
            var start = 0
            while start + 12 <= bytes.count {
                while start + 1 < bytes.count, bytes[start] != sync[0] || bytes[start + 1] != sync[1] { start += 1 }
                guard start + 12 <= bytes.count else { break }
                // 实测有的固件回包用 59 44 4C（"YDL"），也有直接回 0x3C 的。
                guard bytes[start + 2] == responseProtocolID || bytes[start + 2] == requestProtocolID else {
                    start += 2; continue
                }
                let totalLength = readBE32(bytes, start + 3)
                guard (8...1_048_576).contains(totalLength) else { start += 2; continue }
                let end = start + totalLength + 7
                guard end <= bytes.count else { break }
                guard bytes[end - 2] == trailer[0], bytes[end - 1] == trailer[1] else { start += 2; continue }
                let dataLength = readBE32(bytes, start + 8)
                guard dataLength == totalLength - 8 else { start = end; continue }
                // The legacy client logs a checksum warning and keeps parsing; do the same.
                frames.append(Frame(command: bytes[start + 7],
                                    data: Data(bytes[(start + 12)..<(start + 12 + dataLength)])))
                start = end
            }
            buffer.removeAll(keepingCapacity: true)
            if start < bytes.count { buffer.append(contentsOf: bytes[start...]) }
            return frames
        }

        private func readBE32(_ bytes: [UInt8], _ offset: Int) -> Int {
            (Int(bytes[offset]) << 24) | (Int(bytes[offset + 1]) << 16)
                | (Int(bytes[offset + 2]) << 8) | Int(bytes[offset + 3])
        }
    }

    /// Canvas reported by the meter in the 0x20 response; falls back exactly
    /// like the legacy client when the value is out of range or too short.
    static func parseDisplayConfig(_ data: Data) -> DisplayConfig {
        guard data.count >= 8, [UInt8](data.prefix(8)).count == 8 else {
            return DisplayConfig(width: fallbackWidth, height: fallbackHeight, imageFormat: 0, capabilities: 0, maxFPS: 1)
        }
        let bytes = [UInt8](data)
        func be16(_ offset: Int) -> Int { (Int(bytes[offset]) << 8) | Int(bytes[offset + 1]) }
        let width = (320...4096).contains(be16(0)) ? be16(0) : fallbackWidth
        let height = (160...2160).contains(be16(2)) ? be16(2) : fallbackHeight
        return DisplayConfig(width: width, height: height, imageFormat: bytes[4],
                             capabilities: bytes[6], maxFPS: max(Int(bytes[7]), 1))
    }

    // MARK: - Wallpaper service (TCP 8880)

    static let wallpaperStartPayload: [UInt8] = [0x05, 0x9A, 0xF3, 0xFF, 0x00, 0x00, 0x05, 0x9A]
    static let wallpaperParamReserved: [UInt8] = [0xF6, 0xFF, 0xFF, 0xFF]
    static let wallpaperEndSuccessPayload: [UInt8] = [0xFD, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]

    /// 壁纸内层帧：cmd + u32be(len) + data
    static func wallpaperInner(cmd: UInt8, payload: [UInt8]) -> [UInt8] {
        [cmd] + uint32BE(payload.count) + payload
    }

    /// 壁纸外层帧：YD + protoId + u32be(inner+3) + inner + checksum + KJ
    static func wallpaperFrame(inner: [UInt8]) -> [UInt8] {
        var frame: [UInt8] = [0x59, 0x44, requestProtocolID]
        frame.append(contentsOf: uint32BE(inner.count + 3))
        frame.append(contentsOf: inner)
        let sum = (Int(requestProtocolID) + frame[3...6].reduce(0) { $0 + Int($1) }
            + inner.reduce(0) { $0 + Int($1) }) & 0xFF
        frame.append(UInt8(sum))
        frame.append(contentsOf: [0x4B, 0x4A])
        return frame
    }

    struct WallpaperInnerFrame { let cmd: UInt8; let data: [UInt8] }

    /// 仪表壁纸参数：u16be 宽、u16be 高、格式字节（0 NV21-JPEG / 1 PNG / 2 JPEG / 3 杰理 RLE）。
    struct WallpaperDisplay { let width: Int; let height: Int; let type: UInt8 }

    static func parseWallpaperDisplay(_ data: [UInt8]) -> WallpaperDisplay? {
        guard data.count >= 8, let width = readUInt16BE(data, 0), let height = readUInt16BE(data, 2),
              (1..<4097).contains(width), (1..<4097).contains(height) else { return nil }
        let rawType = data[4]
        return WallpaperDisplay(width: width, height: height, type: rawType <= 3 ? rawType : 0)
    }

    /// 壁纸心跳载荷与导航心跳一致，年份取两位。
    static func wallpaperHeartbeatPayload(date: Date = Date()) -> [UInt8] {
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let year = parts.year.map { $0 % 100 } ?? 0
        return [UInt8(max(0, year)), UInt8(parts.month ?? 1), UInt8(parts.day ?? 1),
                UInt8(parts.hour ?? 0), UInt8(parts.minute ?? 0), UInt8(parts.second ?? 0), 0xFF, 0xFF]
    }

    /// 壁纸数据分片载荷：CRC(2, LE) + u16be(分片长) + u32be(0) + u32be(总长) + u32be(偏移) + u32be(时间戳)
    static func wallpaperChunkPayload(image: [UInt8], offset: Int, length: Int) -> [UInt8] {
        let crc = crc16Modbus(Data(image))
        var payload = [UInt8(crc & 0xFF), UInt8((crc >> 8) & 0xFF)]
        payload.append(contentsOf: uint16BE(length))
        payload.append(contentsOf: uint32BE(0))
        payload.append(contentsOf: uint32BE(image.count))
        payload.append(contentsOf: uint32BE(offset))
        payload.append(contentsOf: uint32BE(Int(Date().timeIntervalSince1970 * 1000)))
        return payload
    }

    // MARK: - Helpers

    static func uint16BE(_ value: Int) -> [UInt8] { [UInt8((value >> 8) & 0xFF), UInt8(value & 0xFF)] }

    static func uint32BE(_ value: Int) -> [UInt8] {
        [UInt8((value >> 24) & 0xFF), UInt8((value >> 16) & 0xFF),
         UInt8((value >> 8) & 0xFF), UInt8(value & 0xFF)]
    }

    static func uint32LE(_ value: Int) -> [UInt8] {
        [UInt8(value & 0xFF), UInt8((value >> 8) & 0xFF),
         UInt8((value >> 16) & 0xFF), UInt8((value >> 24) & 0xFF)]
    }

    static func readUInt16BE(_ bytes: [UInt8], _ offset: Int) -> Int? {
        guard offset >= 0, offset + 2 <= bytes.count else { return nil }
        return (Int(bytes[offset]) << 8) | Int(bytes[offset + 1])
    }

    static func readUInt32BE(_ bytes: [UInt8], _ offset: Int) -> Int? {
        guard offset >= 0, offset + 4 <= bytes.count else { return nil }
        return (Int(bytes[offset]) << 24) | (Int(bytes[offset + 1]) << 16)
            | (Int(bytes[offset + 2]) << 8) | Int(bytes[offset + 3])
    }

    private static func appendBE16(_ value: UInt16, to data: inout Data) {
        data.append(UInt8(value >> 8))
        data.append(UInt8(value & 0xFF))
    }

    private static func appendBE32(_ value: UInt32, to data: inout Data, at offset: Int? = nil) {
        if let offset { data.replaceSubrange(offset..<offset + 4, with: [
            UInt8((value >> 24) & 0xFF), UInt8((value >> 16) & 0xFF),
            UInt8((value >> 8) & 0xFF), UInt8(value & 0xFF)]) }
        else {
            data.append(UInt8((value >> 24) & 0xFF))
            data.append(UInt8((value >> 16) & 0xFF))
            data.append(UInt8((value >> 8) & 0xFF))
            data.append(UInt8(value & 0xFF))
        }
    }

    static func checksum(_ bytes: [UInt8]) -> UInt8 {
        var sum = 0
        for byte in bytes { sum = (sum + Int(byte)) & 0xFF }
        return UInt8(sum)
    }
}
