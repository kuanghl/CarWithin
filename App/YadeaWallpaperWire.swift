import Foundation

/// 雅迪壁纸服务（TCP 8880）用的帧编码，独立于导航投屏协议。
enum YadeaWallpaperWire {
    static let requestProtocolID: UInt8 = 0x3C
    static let responseProtocolID: UInt8 = 0x4C
    static let packetSize = 1434
    static let wallpaperPort: UInt16 = 8880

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

    /// JL RLE block compressor used by the instrument's "杰理 RLE" image format.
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
}
