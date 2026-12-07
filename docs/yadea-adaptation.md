# 雅迪 5/6/7 寸仪表 iOS 适配说明（实验）

## 协议与参考来源

- 参考实现：`fw867/hypercar` 与 `ghhccghk/hypercar` 的 `YadeaWire.kt`、`YadeaTransport.kt`、`YadeaAp.kt`（GPL-3.0）。
- 最新参考：`https://github.com/korzhao/CarWithin.git`
- iOS 侧新增文件：
  - `App/YadeaProtocol.swift`：TCP/UDP 帧编解码（`YD<` / `YDL` 头、`KJ` 尾、SUM8、Modbus CRC-16）、`0x20` 分辨率/帧率协商解析、1434 字节 UDP 分片与 `YD…ICM` 热点凭据推算；另有目标帧率（自动/6/8/10/15/20）与画质档位（目标 34/48/80/80 KiB+分片间隔，高画质使用更高 JPEG 质量阶梯）预设。
  - `App/YadeaConnection.swift`：TCP 8888 控制会话（`SO_KEEPALIVE` 断电检测、1 Hz `0x1F` 心跳、`0x10` 启动、`0x11` NAV_END、`0x13` 优雅停止、`0xF1` NRC 检测、非阻塞健康轮询与前景探测）与 UDP 8889 图像发送（按画质档位分片节流）。
  - `App/YadeaOutput.swift`：解码与 JPEG 编码/发送解耦，复用 `TailingH264Decoder` 与 `InstrumentVideoCanvas`（铺满裁切、缩放/上下位移、1:1 点对点无缩放快路径、自适应 JPEG 质量、锁屏瞬间恢复、动态 IP 自动重连与 BMS 卡片叠加），将 CarPlay H.264 压缩为档位体积内的 JPEG 投屏到雅迪仪表。

## 推荐仪表固件版本与连接方式

| 仪表尺寸 | iOS 连接方式 | 参考最低仪表固件版本 |
| --- | --- | --- |
| 5 寸 | 加入仪表 AP 热点（`YD…ICM`） | 1.44 |
| 6 寸 | 加入仪表 AP 热点（`YD…ICM`） | 1.28 |
| 7 寸 | 加入仪表 AP 热点或填入仪表局域网 IP | 1.94 |

> iOS 系统未开放 Wi-Fi Direct（P2P）接口，因此无法像 Android 版那样自动走 P2P 扫描，需先在系统「设置 → 无线局域网」连接仪表 AP 热点。

## 热点密码推算规则

- **通过车辆蓝牙 MAC**：`SSID = "YD" + MAC 后 4 字节大写十六进制 + "ICM"`；Wi-Fi MAC 为蓝牙 MAC 第 2 字节加 `0x82`（模 256），密码为 `Yadea@<Wi-Fi MAC>`。
- **通过热点名称与 BSSID**：取 `ICM` 前 2 位十六进制与 BSSID 第 2–5 字节组装 `C1:B2:B3:B4:B5:<last2>`，密码为 `Yadea@<MAC>`。
- 可直接在 App 内「输出设置 → 推算雅迪热点与密码」计算并一键保存为 Wi-Fi 预设。

## 投屏调优与后台启动

- 「目标帧率」自动档读取仪表 `0x20` 上报的 maxFPS 并夹在 5–20；固定档直接覆盖。
- 「画质与抗卡顿」同时决定 JPEG 质量阶梯、单帧目标体积和 UDP 分片间隔；Wi-Fi 拥塞时再临时降到约 5 FPS / 56 KiB。
- 「画面缩放」「上下位置」在铺满裁切的基础上做微调，用于避开仪表状态栏与黄色 P 指示。
- 快捷指令「启动/停止 CarWithin 投屏」走 `AudioPlaybackIntent`，可在锁屏后台直接开投；首次升级需解锁打开一次 App 完成钥匙串 `AfterFirstUnlock` 权限迁移。
- 分析开关已合并：一个「BLE 遥测 + Wi-Fi 抓包」开关同时控制 BLE 整车遥测解析与 BLE/Wi-Fi JSONL 抓包，默认关闭。

## 验证范围与已知边界

- 已通过本地协议单元测试与回环（`127.0.0.1`）TCP/UDP 会话测试（`Tools/test_yadea.sh`）以及 Xcode arm64 Release 编译验证。
- 实车联调、不同年份/固件的雅迪仪表出画、长时间锁屏续传及 7 寸仪表 AP 兼容性仍需对应实车验证。
