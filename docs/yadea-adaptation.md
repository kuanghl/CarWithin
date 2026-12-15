# 雅迪 4.3/5/6/7 寸仪表 iOS 适配说明（实验）

## 协议与参考来源

- 参考实现：`fw867/hypercar` 与 `ghhccghk/hypercar` 的 `YadeaWire.kt`、`YadeaTransport.kt`、`YadeaAp.kt`（GPL-3.0）。
- 最新参考：`https://github.com/korzhao/CarWithin.git`
- iOS 侧新增文件：
  - `App/YadeaProtocol.swift`：TCP/UDP 帧编解码（`YD<` / `YDL` 头、`KJ` 尾、SUM8、Modbus CRC-16）、`0x20` 分辨率/帧率协商解析、1434 字节 UDP 分片与 `YD…ICM` 热点凭据推算；另有目标帧率（自动/6/8/10/15/20）与画质档位（目标 34/48/80/80 KiB+分片间隔，高画质使用更高 JPEG 质量阶梯）预设。
  - `App/YadeaConnection.swift`：TCP 8888 控制会话（`SO_KEEPALIVE` 断电检测、1 Hz `0x1F` 心跳、`0x10` 启动、`0x11` NAV_END、`0x13` 优雅停止、`0xF1` NRC 检测、非阻塞健康轮询与前景探测）与 UDP 8889 图像发送（按画质档位分片节流）。
  - `App/YadeaOutput.swift`：解码与 JPEG 编码/发送解耦，复用 `TailingH264Decoder` 与 `InstrumentVideoCanvas`（铺满裁切、缩放/上下位移、1:1 点对点无缩放快路径、自适应 JPEG 质量、锁屏瞬间恢复、动态 IP 自动重连与 BMS 卡片叠加），将 CarPlay H.264 压缩为档位体积内的 JPEG 投屏到雅迪仪表；并支持表盘帧覆盖、动态校准测试图、显示区域裁剪与仪表按键上行帧识别。
  - `App/Dashboard.swift`、`AeroNavDashboardRenderer.swift`、`TrackDashboardRenderer.swift`、`NavFirstConfig.swift`、`NavFirstSensors.swift`、`AmapRideNavigation.swift`、`YadaCommunityThemes.swift`、`YadaKeyMap.swift`、`DashboardAnimationPreviewController.swift`：移植自 `BanananaKK/YadaFlow` iOS 1.0.3 的 M Power / 领航 / F1 骑行表盘、高德骑行导航、地图快照与运动传感器辅助、社区主题与仪表按键映射。

## 骑行表盘与导航（YadaFlow 移植）

- 在首页雅迪卡片点「骑行表盘」：CarPlay 投屏中可叠加表盘（返回键/主页键切回 CarPlay），未启动 CarPlay 时也可单独投送表盘到雅迪仪表。
- 表盘主题：M Power（运动/组件化）、领航（路线/转向/地图）、F1（竞速/加速成绩）；支持跟随系统/亮白/暗黑配色与社区主题 JSON 导入。
- 高德骑行导航：在表盘内进入导航，首次填写高德 **Web 服务 Key**（保存在本机钥匙串）；搜索和规划路线时会把相关位置/目的地发送给高德。也可用 Apple 地图快照底图。
- 仪表型号：4.3 寸 480×272、5 寸 800×384、6 寸 960×384、7 寸星舰 1024×448；支持显示区域裁剪与动态校准测试图。
- 仪表按键（可选）：在「输出设置 → 雅迪 → 仪表按键」按日志中的十六进制上行帧配置。
- 新增权限用途：定位（车速/里程/导航，表盘激活时可后台更新）、运动传感器（领航/F1 加速度）、媒体资料库（音乐小组件）、后台定位模式。
- 「输出设置 → 雅迪 → 表盘预览与开机动画」可离线查看三套主题在 4.3/5/6/7 寸与日/夜配色的预览；「开机动画播放」直接进入离线演示（领航 / F1 支持，M Power 为静态预览），离开页面自动停止。

## 推荐仪表固件版本与连接方式

| 仪表尺寸 | iOS 连接方式 | 参考最低仪表固件版本 |
| --- | --- | --- |
| 4.3 寸（测试档） | 加入仪表 AP 热点（`YD…ICM`），独立表盘优先 | 待实车确认 |
| 5 寸 | 加入仪表 AP 热点（`YD…ICM`） | 1.44 |
| 6 寸 | 加入仪表 AP 热点（`YD…ICM`） | 1.28 |
| 7 寸 | 加入仪表 AP 热点或填入仪表局域网 IP | 1.94 |

> iOS 系统未开放 Wi-Fi Direct（P2P）接口，因此无法像 Android 版那样自动走 P2P 扫描，需先在系统「设置 → 无线局域网」连接仪表 AP 热点。

## 热点密码推算规则

- **通过车辆蓝牙 MAC**：`SSID = "YD" + MAC 后 4 字节大写十六进制 + "ICM"`；Wi-Fi MAC 为蓝牙 MAC 第 2 字节加 `0x82`（模 256），密码为 `Yadea@<Wi-Fi MAC>`。
- **通过热点名称与 BSSID**：取 `ICM` 前 2 位十六进制与 BSSID 第 2–5 字节组装 `C1:B2:B3:B4:B5:<last2>`，密码为 `Yadea@<MAC>`。
- 可直接在 App 内「输出设置 → 推算雅迪热点与密码」计算并一键保存为 Wi-Fi 预设。

## 投屏调优

- 「目标帧率」自动档读取仪表 `0x20` 上报的 maxFPS 并夹在 5–20；固定档直接覆盖。
- 「画质与抗卡顿」同时决定 JPEG 质量阶梯、单帧目标体积和 UDP 分片间隔；Wi-Fi 拥塞时按当前档位临时降速降体积。
- 「画面缩放」「上下位置」在铺满裁切的基础上做微调，用于避开仪表状态栏与黄色 P 指示。
- 分析开关已合并：一个「BLE 遥测 + Wi-Fi 抓包」开关同时控制 BLE 整车遥测解析与 BLE/Wi-Fi JSONL 抓包，默认关闭。

## 验证范围与已知边界

- 已通过本地协议单元测试与回环（`127.0.0.1`）TCP/UDP 会话测试（`Tools/test_yadea.sh`）以及 Xcode arm64 Release 编译验证。
- 实车联调、不同年份/固件的雅迪仪表出画、长时间锁屏续传及 7 寸仪表 AP 兼容性仍需对应实车验证。

## 连接操作

包括两种操作指导(普通浏览器投屏和雅迪 G5 Pro II Carplay 投屏)：

1. 信道查询

```sh
# windows 下 Wi-Fi 信道查询
netsh wlan show interfaces

# iphone 下 Wi-Fi 信道查询
https://www.icloud.com/shortcuts/466cbf244b7942b8bd874c4f536b1b52
```

2. 配置 Wi-Fi 与 网络中的信息和投屏

```sh
# 1. 配置信息
# Wi-Fi 名称 ----> SSID
# 密码       ----> Password
# 兼容信道   ----> 使用上述查询所得的信道

# 2. 投屏

# 2.1 普通浏览器投屏
# 打开 CarWithin
# iPhone 点击系统中的 Wi-Fi 图标，断开重连 --> 启动本机 Carplay 即可完成投屏
# (仅此一次，之后不需要再做同样的操作，除非更新CarWithin)
# (后续仅需连接 WiFi --> 打开 CarWithin --> 启动本机 Carplay 即可完成投屏)

# 2.2 雅迪 G5 Pro II Carplay 投屏
# 打开 CarWithin
# 先用 "雅迪智行app" 使用导航投屏一次，然后关闭导航投屏
# iPhone 点击系统中的 Wi-Fi 图标，断开重连 --> 启动本机 Carplay 即可完成投屏
# (仅此一次，之后不需要再做同样的操作，除非更新CarWithin)
# (后续仅需连接 WiFi --> 打开 CarWithin --> 启动本机 Carplay 即可完成投屏)

# 3. 每次更新 CarWithin，要将前置操作重复一次
```
