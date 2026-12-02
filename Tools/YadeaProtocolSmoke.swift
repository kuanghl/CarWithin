// Run Tools/test_yadea.sh. Covers the YD/KJ envelope, response parser,
// negotiated canvas and the wallpaper framing the meter ACKs.
import Foundation

private enum TestError: Error { case failed(String) }
private func expect(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
    if try !condition() { throw TestError.failed(message) }
}

@main
struct YadeaTests {
    static func main() throws {
        let request = YadeaProtocol.frame(command: YadeaProtocol.cmdStartRequest, payload: Data([1, 2]))
        try expect(Array(request.prefix(3)) == [0x59, 0x44, 0x3C], "请求头")
        try expect(Array(request[3..<7]) == [0, 0, 0, 10], "总长字段 = 载荷 + 8")
        try expect(request[7] == 0x10, "命令")
        try expect(Array(request[8..<12]) == [0, 0, 0, 2], "载荷长")
        try expect(YadeaProtocol.checksum(Array(request[2..<14])) == request[14], "校验和")
        try expect(Array(request.suffix(2)) == [0x4B, 0x4A], "帧尾")

        let payload = Data([0x03, 0x20, 0x01, 0xE0, 2, 0, 0x01, 30])
        let response = YadeaProtocol.frame(command: YadeaProtocol.cmdStartResponse,
                                           payload: payload, protocolID: YadeaProtocol.responseProtocolID)
        // 0x20 回包用 0x4C；个别固件直接回 0x3C，解析器都应接受。
        let echo = YadeaProtocol.frame(command: YadeaProtocol.cmdStartResponse, payload: payload)
        var parser = YadeaProtocol.Parser()
        parser.ingest(Data([0x00, 0x59]) + response + echo)
        let frames = parser.frames()
        try expect(frames.count == 2, "解析两帧，实际 \(frames.count)")
        try expect(frames.allSatisfy { $0.command == 0x20 && $0.data == payload }, "回包内容")
        try expect(parser.frames().isEmpty, "缓冲区已清空")

        let config = YadeaProtocol.parseDisplayConfig(payload)
        try expect(config.width == 800 && config.height == 480, "画布 800×480")
        try expect(config.imageFormat == 2 && config.capabilities == 1 && config.maxFPS == 30, "画布参数")

        let chunk = YadeaProtocol.imageChunkPayload(imageCRC: 0x1234, chunkBytes: 1434, sequence: 7,
                                                   totalBytes: 9000, offset: 2868, timestampMilliseconds: 99)
        try expect(Array(chunk.prefix(2)) == [0x34, 0x12], "CRC 小端")
        try expect(Array(chunk[2..<4]) == [0x05, 0x9A], "分片长")
        try expect(Array(chunk[4..<8]) == [0, 0, 0, 7], "帧序号")
        try expect(Array(chunk[8..<12]) == [0, 0, 0x23, 0x28], "整帧长")
        try expect(Array(chunk[12..<16]) == [0, 0, 0x0B, 0x34], "偏移")
        try expect(Array(chunk[16..<20]) == [0, 0, 0, 99], "时间戳")

        let inner = YadeaProtocol.wallpaperInner(cmd: 0x10, payload: YadeaProtocol.wallpaperStartPayload)
        try expect(Array(inner.prefix(5)) == [0x10, 0, 0, 0, 8], "壁纸内层头")
        let outer = YadeaProtocol.wallpaperFrame(inner: inner)
        try expect(Array(outer.prefix(3)) == [0x59, 0x44, 0x3C], "壁纸外层头")
        try expect(YadeaProtocol.readUInt32BE(outer, 3) == inner.count + 3, "壁纸外层长")
        try expect(Array(outer.suffix(2)) == [0x4B, 0x4A], "壁纸帧尾")

        let display = YadeaProtocol.parseWallpaperDisplay([0x03, 0x20, 0x01, 0xE0, 2, 0, 0, 0])
        try expect(display?.width == 800 && display?.height == 480 && display?.type == 2, "壁纸画布")
        try expect(YadeaProtocol.parseWallpaperDisplay([0, 0, 0, 0]) == nil, "无效壁纸画布")

        let wallpaperChunk = YadeaProtocol.wallpaperChunkPayload(image: [0x55, 0xAA], offset: 3, length: 2)
        try expect(wallpaperChunk.count == 20, "壁纸分片头 20 字节")
        try expect(Array(wallpaperChunk[2..<4]) == [0, 2], "壁纸分片长")

        // 杰理 RLE：20 个红色像素压成 repeat 块，末尾蓝色像素走 raw 块。
        let red: [UInt8] = [0x00, 0xF8]
        let blue: [UInt8] = [0x1F, 0x00]
        let row = Array(repeating: red, count: 20).flatMap { $0 } + blue
        let compressed = YadeaProtocol.rleCompressRow(row, pixelSize: 2)
        try expect(Array(compressed[0..<3]) == [0x94, 0x00, 0xF8], "重复块")
        try expect(Array(compressed[3..<6]) == [0x01, 0x1F, 0x00], "原始块")
        try expect(compressed.count == 6, "RLE 行长度")

        func rleDecompress(_ bytes: [UInt8], pixelSize: Int) -> [UInt8] {
            var output: [UInt8] = []
            var index = 0
            while index < bytes.count {
                let control = Int(bytes[index]); index += 1
                let count = control & 0x7F
                if control & 0x80 != 0 {
                    let pixel = Array(bytes[index..<(index + pixelSize)])
                    index += pixelSize
                    for _ in 0..<count { output.append(contentsOf: pixel) }
                } else {
                    output.append(contentsOf: bytes[index..<(index + count * pixelSize)])
                    index += count * pixelSize
                }
            }
            return output
        }
        try expect(rleDecompress(compressed, pixelSize: 2) == row, "RLE 往返")

        print("Yadea protocol smoke: OK")
    }
}
