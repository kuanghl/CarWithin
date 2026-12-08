# CarWithin

[English](README.en.md) · **简体中文**

[![Platform: iOS 16.0+](https://img.shields.io/badge/iOS-16.0%2B-blue)](#下载与安装) [![Status: released](https://img.shields.io/badge/status-released-brightgreen)](#快速开始) [![Release](https://img.shields.io/github/v/release/kuanghl/CarWithin?label=release)](https://github.com/kuanghl/CarWithin/releases/tag/v1.0.21)

CarWithin 在同一台 iPhone 上启动、显示和触控本机 CarPlay。你可以直接在 iPhone 上用导航、音乐等 CarPlay 应用，也可以把画面送到同一局域网的车机浏览器、平板、电脑或另一台手机。浏览器接收支持触控回传。

![CarWithin 连接示意图：iPhone 本机显示，也可输出到浏览器、无线 CarLife、兼容仪表或实验性 AirPlay。](docs/images/carwithin-connections-zh.png)

## 下载与安装

**CarWithin 官方下载入口：** 请从本仓库的 GitHub Releases 下载。APK、IPA 和对应源码均以发布页附件为准。

### iPhone / iPad

- [从 GitHub Releases 下载](https://github.com/kuanghl/CarWithin/releases/tag/v1.0.21)。当前版本为 **1.0.21（构建 34）**。
- 下载 `CarWithin-1.0.21-unsigned.ipa`，用支持 IPA 的侧载工具按自己的签名方式签名并安装。按设备提示完成开发者信任或开启开发者模式。
- 最低安装目标为 iOS/iPadOS 16.0，arm64；iOS 15 不支持安装。安装目标降低不等于所有旧系统均已实测，iOS 16.x 的本机 CarPlay、声音和后台行为仍需对应设备验证。实际可用性取决于设备、系统版本和签名方式。CarWithin 使用 iOS 私有接口，系统升级后可能需要重新验证。
- 广播扩展的 Bundle ID 是主 App ID 加 `.TDSCarKitBroadcast`；重新签名时描述文件需要覆盖这个 ID（通配符即可）。
- 未签名 IPA 不含嵌入的 entitlements，重新签名时权限取自你的描述文件。若需要自动读取当前 Wi-Fi 名称，请在 App ID 开启 Access WiFi Information（`com.apple.developer.networking.wifi-info`）。局域网和 Bonjour 使用系统本地网络权限，不需要 multicast entitlement。
- 维护者发布：推送 `v*` 标签（如 `git tag v1.0.21 && git push origin v1.0.21`）会触发 GitHub Actions 构建，并创建同名 Release、上传 `CarWithin-<版本>-unsigned.ipa`。

### Android

[下载 Android 1.0.10 APK](https://github.com/xmz28/CarWithin/releases/download/android-v1.0.10/CarWithin-Android-1.0.10.apk) · [发布说明](https://github.com/xmz28/CarWithin/releases/tag/android-v1.0.10) · [对应源码](https://github.com/xmz28/CarWithin/releases/download/android-v1.0.10/CarWithin-Android-1.0.10-source.zip) · [安装与仪表兼容说明](android/README.md)

- 最低支持 Android 8.0。同机 CarLife 需要兼容的车联组件。
- 已安装公开版的用户可在「设置 → 关于 → 检查更新」升级。

## 1.0.21 更新

- 合并上游 CarWithin-main：新增 CarLink 直连、春风 800MT-X、无极 250RR 实验档，改善 iOS 16 启动时序与仪表自动启动。
- 修复关闭画中画后本机预览残留系统遮罩；精简 EasyConn 依赖并补充 CarLink 编译配置。
- 台铃七寸继续使用独立编号 61；春风 800MT-X 和无极 250RR 分别使用 63/64，CarLink 直连使用 201，避免与现有持久化档位冲突。
- 合入上游新增的「启动本机 CarPlay」「停止 CarPlay」快捷指令动作，可与「无线局域网」触发条件配合使用；动作会打开 App 并沿用当前输出档位。
- 保留雅迪投屏、信道查询、前置操作提示、遥测导出与清理等本地功能。

## 1.0.20 更新

- CarPlay 停止时立即断开雅迪车辆 BLE、关闭遥测解析和 BLE/Wi-Fi 抓包写入；控制连接断开后新增 2 秒看门狗兜底。
- 遥测页将「导出遥测 CSV」和「导出 BLE + Wi-Fi 抓包 JSONL」拆成两行，分别导出；两类数据也分别清理。
- 「诊断与实验 › 日志」新增「清空诊断日志」。
- 遥测 CSV、原始抓包、诊断日志三处清理动作均增加二次确认。
- 移除首页雅迪卡片的重复「连接设置」入口，统一从设置页「输出设置」进入。

## 1.0.19 更新

- 合并上游 CarWithin-main 1.0.11（29 个提交）：新增台铃 7 寸、升仕 150D、极核 AE3／AE3i 5 寸实验档，以及贝纳利 552X / EasyConn 旧版视频链路。
- 修正极核 AE5i Pro 和贝纳利 552X 24 款通用档的初始画布；改善九号 5／7 寸回连、首驱断线处理，以及春风和极核 6.2 寸回连超时后的自动启动。
- 新安装默认关闭灵动岛与实时活动，已保存的设置继续生效。
- 台铃 7 寸使用独立持久化编号 61；旧上游保存的 54 会根据台铃地址自动迁移。
- 保留雅迪投屏、帧率/画质/缩放调节、BLE+Wi-Fi 分析开关和全部既有车型预设。

## 1.0.18 更新

- 移除快捷指令「启动/停止 CarWithin 投屏」与锁屏后台自动开投设置页，继续使用应用内「连上仪表 Wi-Fi 自动启动 / 自动启动 CarPlay」按钮；相应钥匙串后台读取改动已回退。
- 雅迪停止投屏时忽略 `0x11 NAV_END` 的 `0xF1` 拒绝，继续等待 `0x13` 停止确认。
- 关闭雅迪「断线自动重连」后，状态提示会引导使用「立即重连仪表」；拥塞日志改为按当前档位输出。
- 「高画质」目标体积改为协议硬上限 80 KiB；补全新设置文案的英文翻译。
- 九号 7 寸回连超时统一使用共享常量，并补充会话切换注释。

## 1.0.17 更新

- 合并上游 CarWithin-main：九号 5/7 寸断线重连与 KCP 会话恢复、可选蓝牙逐帧日志、极核 AE5i/AE5i Pro 1024×484 全屏画布修正，以及 Android 电池设置与 BMS 记录更新。
- 雅迪新增目标帧率（自动/6–20 FPS）、画质与抗卡顿档位、画面缩放、上下位置和断线自动重连设置。
- 雅迪画面默认改为铺满裁切，可用缩放/上下位置避开仪表状态栏和黄色 P 指示。
- 新增「启动/停止 CarWithin 投屏」快捷指令动作，可在锁屏后台直接开投；MFi 身份钥匙串改为首次解锁后即可读取（1.0.18 已移除）。
- BLE 整车遥测与 BLE + Wi-Fi 协议抓包合并为一个分析开关，默认关闭；旧设置会自动迁移。
- 雅迪停止投屏时先发送 `0x11 NAV_END`，再发送 `0x13` 停止命令。

## 1.0.16 更新

- 同步上游 1.0.10：张雪 820R、极核 AE6、五羊本田 NWG150、豪爵 UFR150、车把按键/音量控制、BMS 扫描排序与 ANT 通道更新、凯越 450RR 断线恢复。
- 新增统一的 BLE + Wi-Fi 协议抓包：`CaptureLogger` 落盘、`CaptureRecord` 统一 JSONL 记录、`BLEHooks` 接入 GATT 回调、`WiFiHooks` 接入 TCP 8888 与 UDP 8889。
- BLE 记录广播、服务/特征、所有读写和通知；Wi-Fi 记录完整 TCP 控制帧、JPEG 帧序号/长度和首个 UDP 分片头。鉴权密钥仍会脱敏。
- 可在「雅迪 → 蓝牙整车遥测」或输出设置中导出 `CarWithin-yadea-capture-*.jsonl`，直接用于 Python 解码和补齐 BMS/控制协议。
- BLE 遥测和 BLE + Wi-Fi 协议抓包改为独立分析开关，默认关闭；关闭时不会自动连接车辆蓝牙、解析/记录遥测或写抓包文件，正常 Wi-Fi 投屏不受影响（1.0.17 起合并为一个分析开关）。

## 1.0.15 更新

- 合并上游 CarWithin 1.0.9：九号自动启动/回连、浏览器回连、更多仪表自动启动、凯越 800X 硬汉、首驱 5 寸 JPEG、投屏快捷指令与实时活动、ANT 重连。
- 雅迪新增「全屏无遮拦（保留原车速度圈 / P）」：CarPlay 画面直接铺满 800×480，不再预留顶部 48 / 底部 72 的安全区；仪表自带的黄色 P 和速度圈仍可叠加保留。
- 雅迪显示区域页新增独立预设，可随时在「全屏无遮拦」和「安全区避让」之间切换。

## 1.0.14 更新

- 雅迪蓝牙遥测页新增「原始 BLE 抓包」：记录广播、服务/特征、所有写入和通知的完整字节，包括当前无法解析的报文。
- 支持导出 TXT 协议分析包；鉴权帧中的密钥已脱敏，其余原始帧保留，便于补齐雅迪 BMS、电池温度/容量/单体及控制协议。
- 抓包保留最近 2 万帧，可随时清空；不影响已有的遥测 CSV。

## 1.0.9 更新

- **九号自动启动与回连**：开启「仪表自动启动」后，回到车旁，iPhone 连上仪表 Wi-Fi，打开 CarWithin 即可自动启动 CarPlay。需要蓝牙唤醒的车辆先完成配对。离车后再回来，九号 4.3／5 寸支持自动恢复投屏，已通过实车测试。 4.3／5／7 寸分别保存配对记录，配对后自动选中车辆。
- **浏览器输出**：连接无响应时自动重试，回连时优先请求新画面。连续切换 Wi-Fi 后的后台恢复已验证。
- **仪表自动启动**：支持部分极核、春风、九号车型，以及台铃 4.3 寸和首驱 4.3 寸。可在「连接设置」或「诊断与实验」打开，默认关闭。
- **凯越 800X 硬汉**：新增 592×800 竖屏 H.264 预设。贡献者已用公开版复测出画。
- **首驱仪表**：调整 4.3 寸回连，5 寸提供 H.264 和 JPEG 实验档，6.2 寸按上报尺寸协商。仍待实车复测。
- 改善本机 CarPlay 首帧恢复与 ANT 实时数据重连。新版 iPhone 首帧兼容性已验证，旧 iPhone 和 ANT 实板仍待测试。

## 1.0.13 更新

- 修复横屏进入全屏后退出时可能停留在异常方向、主界面退不出的问题；退出时会恢复进入全屏前的方向。
- 雅迪 BLE 遥测接入电池卡片：开启「电池与 BMS」显示后，可显示车辆电量、总压、电流和功率；车辆未上报的温度、容量和单体显示为 `--`。
- 雅迪电池卡片默认只在遥测页和 BMS 预览中显示，不再叠加到 CarPlay 全屏或仪表画面；如确需叠加，可在「输出设置 → 雅迪 → 流畅与便捷」手动开启。
- 修复雅迪电流原始值为 0 时被解析成 -1000 A、功率 -77800 W 的问题。

## 1.0.12 更新

- 全屏显示新增触控锁定/解锁：锁定后触摸不会传给 CarPlay，点屏幕或锁按钮即可解锁，避免行车中误触。
- 全屏显示新增横屏/竖屏切换；切换会旋转全屏界面，CarPlay 输出尺寸仍以启动时协商的规格为准。

## 1.0.11 更新

- 雅迪投屏加入 UDP 拥塞自适应：Wi-Fi 发送缓冲区繁忙时临时降到 5 FPS、单帧上限 56 KiB，恢复后自动回到正常码率和帧率，减少连续跳帧。
- 雅迪投屏启动时默认自动连接上次使用的车辆蓝牙，作为后台保活和遥测通道；可在「输出设置 → 雅迪 → 流畅与便捷」关闭。
- 后台仍然保留 1.0.10 的音频会话看门狗和断线持续重连。

## 1.0.10 更新

- 修复锁屏后约数分钟 App 被系统挂起、雅迪投屏中断的问题：后台保活改为极低电平 20 Hz 信号，并每 2 秒检查音频会话是否仍激活；会话失效时立即重新激活。
- 雅迪断线重连不再在 3 分钟后放弃；投屏期间会持续按退避间隔重连，直到手动停止。
- 后台保活每 60 秒记录一次音频会话状态，便于从诊断日志判断是 App 挂起还是仪表断线。

## 1.0.9 更新

- **雅迪 5/6/7 寸仪表（实验）**：新增 TCP 8888 / UDP 8889 投屏、自动协商分辨率、断线重连、自动启动、锁屏恢复和 BMS 卡片叠加。
- **雅迪 BLE 整车遥测**：扫描车辆、推算热点密码，读取电量、车速、电压、电流、温度、续航和里程，支持 CSV 导出。
- **雅迪屏幕镜像直投**：使用 ReplayKit 把高德/百度电动车导航送到仪表，并新增安全区避让预设。
- **雅迪壁纸上传**：保留壁纸上传入口，协议独立维护。
- 雅迪投屏、BLE 遥测和 ReplayKit 镜像移植自 [`korzhao/CarWithin`](https://github.com/korzhao/CarWithin) 的 `main` 分支 `56da6a343cc3617339a135ab5642edbcfdf73a88`。

## 1.0.8 更新

- **首驱仪表**：4.3 寸静止画面会定时补帧。新增 5 寸、6.2 寸实验档，6.2 寸兼容仪表上报的 1024×512 和 1024×544。首驱持续出画仍待实车复测。
- **九号 4.3 寸**：缩短新画面等待发送的时间，已通过实车验证。
- **极核**：修复使用 AE4i Pro+ 档的部分仪表约 10 秒后断开的问题，新增 AE5i Pro 6.2 寸档位。
- **新车型**：新增本田 NS150GX（25 款）、赛科龙 RT150E，以及 Leon 提供的十个实验仪表档。凯越 450RR 曼岛Ⅱ另有独立 H.264 实验档。
- 设置里的「车辆」改为「车辆名称与按钮」，补充开发与测试贡献名单。

## 1.0.7 更新

- 修复凯越 625X 仪表投屏握手。一台实车已确认出画。
- 九号 4.3 寸支持蓝牙配对与自动唤醒。收到有效仪表心跳才发送画面，失联后自动停发。
- 新增「设置 → 画面 → CarPlay 显示区域」，可为不同输出单独设置显示边距。
- 新增本田 NS150LA、NS125LA ABS 5 寸 TFT 和张雪 500RR 25／26 款实验预设。
- BMS 卡片新增大字、拖动布局和剩余／总容量显示，新增电岭只读与小哈广播电量。
- 修复画中画关闭后有时无法重新开启的问题。

本田两项已有贡献者实车出画记录。九号长时间黑屏、张雪不同年款及新 BMS 设备仍需对应硬件复测。

## 1.0.6 更新

- 新增支持首驱 480×208 仪表投屏。
- 新增极核 AE4i Pro+ 仪表入口，改进春风尺寸协商、连接重试和编码恢复。
- 扩展可选 BMS 卡片与多品牌电池接入；新增品牌、板型仍需对应硬件验证。
- 新增其他摩托车仪表方案，改善连接诊断。

首驱成功反馈仅覆盖本次测试仪表；其他型号、固件、锁屏和长期运行仍需分别验证。

## 1.0.5 更新

- 新增极核 SE+ 5/5.5 寸、AE2 Pro 5 寸和春风 5/6.2 寸适配入口，调整仪表菜单顺序。
- 新增可选的蚂蚁 ANT BMS 实时读取与电池卡片，默认关闭。
- App 和浏览器接收页支持中英文；部分新增适配提示仍使用中文。
- 改进 Wi-Fi 密码保存、CarLife 发现及 AirPlay 连接恢复，完善赞赏支持和贡献者名单。
- 设置增加「反馈与建议」，位于「诊断与实验」下、「关于」上。

维护者已验证已有功能的兼容性。新增极核、春风及 ANT BMS 尚缺少维护者对应硬件实测，不把编译或模拟协议测试当作所有型号均已兼容。

</details>

## 快速开始

1. **在 iPhone 上用 CarPlay。** 打开 CarWithin，按提示在「Wi-Fi 与网络」保存当前 Wi-Fi 信息，然后点「启动 CarPlay」。画面出现后即可在 iPhone 上触控，或切换全屏。
2. **用另一台设备接收。** 在「设置 → 当前输出」选择「浏览器」，进入「输出设置」打开「局域网接收页」。让接收设备和 iPhone 连到同一 Wi-Fi。网络可以没有互联网，也可以使用其他设备的热点；运行 CarWithin 的 iPhone 必须加入 Wi-Fi。启动 CarPlay 后，在接收设备的浏览器打开 App 显示的 HTTP 地址。
3. **用本机 Safari 接收。** CarPlay 启动后，进入「设置 → 输出设置」，点「在本机浏览器打开」。如果网页显示「开始播放」，点一下即可。
4. **停止共享。** 用完在 iPhone 上停止 CarPlay。局域网接收页目前没有登录校验，可访问地址的设备可以观看与触控。请在信任的网络中使用。

## 支持列表

| 输出 | 连接方式 | 状态 |
| --- | --- | --- |
| 本机 CarPlay / 浏览器 | 同机 + 局域网 HTTP/HTTPS | 已验证 |
| 无线 CarLife | 车机 Wi-Fi | 可用，取决于车机兼容性 |
| AirPlay | 同一 Wi-Fi 的视频接收器 | 实验 |
| 九号 4.3 / 5 / 7 寸 | 仪表 Wi-Fi，可选 BLE 配对与唤醒 | 已有实车出画记录 |
| 极核 6.2 / SE+ / AE2 / AE4i / AE5i | 仪表 Wi-Fi，自动查找 IP | 部分型号实车验证 |
| 春风 5 / 6.2 寸 | 仪表 Wi-Fi / PXC | 待对应实车验证 |
| 台铃 4.3 寸（TL-DASH-V2） | 仪表 Wi-Fi | 已验证出画与锁屏恢复 |
| 首驱 4.3 / 5 / 6.2 寸 | 仪表 Wi-Fi | 4.3 已验证，5 / 6.2 实验 |
| 本田 NS150LA / NS125LA / NS150GX | 仪表 Wi-Fi | 贡献者实车出画 |
| 赛科龙 RT150E | 仪表 Wi-Fi | 贡献者实验档位 |
| 张雪 500RR 25 / 26 款 | 仪表 Wi-Fi | 实验 |
| 凯越 625X / 450RR 等 | 仪表 Wi-Fi | 625X 实车，其余实验 |
| 雅迪 5 / 6 / 7 寸 | 仪表热点 `YD…ICM`，TCP 8888 / UDP 8889 | 移植版实验；支持 BLE 遥测、屏幕镜像与壁纸 |
| ANT BMS 电池卡片 | BLE | 需对应硬件验证 |

> 状态只代表当前仓库已知的验证范围，不代表所有年款、固件和长时间运行均已兼容。

## 浏览器的 HTTP、HTTPS 与声音

| 方式 | 适用场景 | 默认端口 |
| --- | --- | --- |
| HTTP | 首次连接、排查网络，或浏览器需要 MSE 兼容播放时 | 9888 |
| HTTPS | 浏览器支持 WebCodecs，且希望减少画面延迟时 | 9889 |

HTTP 端口在「设置 → 输出设置」修改；HTTPS 端口和证书在「设置 → HTTPS 设置」修改。HTTPS 端口留空时通常使用 HTTP 端口加 1。始终以 App 当前显示的完整地址为准。

### 配置 HTTPS

1. 先在**接收设备**上打开 HTTP 接收页，再点「配置 HTTPS」。核对页面提示与 iPhone 日志中的证书指纹。
2. **iPhone 或 iPad** 下载并安装描述文件，然后在系统「通用 → 关于本机 → 证书信任设置」中开启对该证书的完全信任。**Android** 下载 Android 证书，按页面指引在系统设置中安装为 CA 证书。菜单名称随系统和品牌而异。
3. 打开 App 显示的 HTTPS 地址。如果浏览器没有 WebCodecs，网页会使用兼容播放。

### 使用域名地址

在「HTTPS 设置」选择地址方案：

- **本地 IP**：直接用手机的局域网地址，按上面步骤安装并信任本地证书。
- **sslip.io**：根据当前 IP 生成域名，无需注册账号。它仍使用本地证书，需要接收设备信任；DNS 解析通常需要互联网。IP 改变后，以 App 显示的新地址为准。
- **DuckDNS**：填写专用的 `name.duckdns.org` 与 Token，点「更新到当前 IP」更新解析。使用外部 ACME 工具申请域名证书，并将含私钥和完整证书链的 P12/PFX 导入 App。App 不自动申请或续期证书；IP 改变后需重新更新解析，证书到期前需重新导入。Token、证书和文件密码保存在本机 Keychain。

域名不建立公网隧道，也不保证绕过特斯拉等车机对局域网访问的限制。DuckDNS 的真实域名、公开证书和车机完整连接尚未验证，不把它写成已适配特斯拉。

### 选择声音输出

- **由 iPhone 输出**是默认方式。声音走 iPhone 当前选中的扬声器或蓝牙设备，iPhone 连上车机蓝牙时可由车机播放。
- **随画面传输（Wi-Fi）**会让浏览器播放伴音。在「设置 → 声音」选择后重新启动 CarPlay。网页先播放画面，再尝试自动出声。如果浏览器拦截音频自动播放，点「开启声音」即可。通话和 Siri 的声音留在 iPhone。
- 电脑网页点「全屏」后可按 Esc 退出。点「统计」可以查看解码模式、丢帧和音频缓冲等信息。

## 画面设置与车辆按钮

- **跟随车机。** 浏览器会报告接收窗口尺寸。多个接收页同时连接时，第一个接收页决定画面规格，其他接收页观看同一视频流。主接收页关闭后，可由剩余接收页接管。
- **固定尺寸。** 如果车机拉伸画面，或遇到黑屏、卡顿，可在「设置 → 画面」试用固定分辨率、30 FPS 和 H.264。配置改变可能需要重启 CarPlay。
- **车辆按钮。** 在「设置 → 车辆」可启用车辆按钮、选取自己的图标，或恢复默认。图标更改在下次启动 CarPlay 时生效。App 全屏时，可从 CarPlay 主屏幕点车辆按钮退出。如果未显示车辆按钮，可以点左上角退出。
- **画中画与后台。** 在设置首页的「后台与画中画」分组选择开启时机，默认为「离开 App 时」，也可选择「出画面后立即」或关闭自动开启。使用锁屏继续运行前，在 iPhone 的「设置 → 通用 → CarPlay → CarWithin」开启「锁定时允许 CarPlay」。画中画只显示实时画面，触控在 App 或浏览器中完成。

## Wi-Fi 预设与常用设置

设置顶部提供「使用说明」「Wi-Fi 与网络」「Wi-Fi 预设」「当前输出」和「输出设置」。选择浏览器输出时也可进入「HTTPS 设置」。

在「Wi-Fi 与网络」添加名称、密码等信息，完成后返回即可自动保存；在「Wi-Fi 预设」可编辑当前预设，开放网络可打开无密码选项。同名 Wi-Fi 只保存一项，再次修改密码会更新原预设。切换网络时，在「Wi-Fi 预设」点选即可。左滑删除预设后还需确认，同时删除该网络保存的密码。Wi-Fi 名称和密码输入时不再反复重建设置页面，减少输入卡顿。固定画面尺寸支持选择常见横屏和竖屏比例。

CarPlay 运行中部分连接设置会锁定，停止后再修改。CarPlay 外观、驾驶位和声音在设置首页；日志位于「诊断与实验」，版本与更新入口位于「关于」。

车型档位标有「实验」时，表示尚缺少该档位的实车出画记录，或现有实测会稳定复现停流。首驱 4.3、5 和 6.2 寸均暂标实验，5 寸 H.264 和 JPEG 两个档位分别保留。

## 其他输出方式

- **无线 CarLife。** 适用于兼容无线 CarLife 的车机。让车机与 iPhone 连到同一 Wi-Fi，在 CarWithin 选择 CarLife，再打开车机上的 CarLife，最后启动本机 CarPlay。车机 IP 可手动填写，留空时自动发现。画面与触控走 CarLife，声音可以走车机蓝牙。输出最高为 H.264、1080p、30 FPS。
- **CarLink（实验）。** 可选的 iPhone 直连输出，适用于在当前 Wi-Fi 提供 ICCOA CarLink 会话的车机。对应车型的持续出画与触控仍待验证。 [连接和构建说明](docs/carlink-direct.md)
- **AirPlay（实验）。** 在输出方式选择 AirPlay，启动 CarPlay 并等待画面就绪。在主界面连接卡片点 AirPlay 图标，选取同一网络中的视频接收器。AirPlay 画面有缓冲，触控仍在 iPhone 上完成，声音沿用 iPhone 或车机蓝牙。

### 主要适配车型

- **九号与台铃**：九号 4.3／5／7 寸、台铃 4.3 寸（TL-DASH-V2）。
- **极核与春风**：极核 AE4 MAX2+ 6.2 寸、AE4i Pro+、AE5i Pro、AE6 Pro、AE2 Pro、SE+，以及春风 5／6.2 寸。
- **摩托车**：凯越 625X、800X 硬汉、450RR 曼岛Ⅱ H.264 档，张雪 820R，本田 NS150LA／NS125LA／NS150GX，赛科龙 RT150E。
- **实验档**：五羊本田 NWG150、豪爵 UFR150 VVL、首驱 4.3／5／6.2 寸等。完整档位见 App「设置 → 当前输出」。

<details>
<summary>展开车型连接步骤与实测说明</summary>

### 凯越 800X 硬汉

让 iPhone 加入仪表 Wi-Fi，选「凯越 800X 硬汉」并启动 CarPlay，再按仪表 **ESC** 键进入投屏页。使用 iPhone 操作，声音由 iPhone 或蓝牙设备输出。 [贡献与实车记录](https://github.com/xmz28/CarWithin/issues/163)

### 凯越 625X

打开仪表互联页面，让 iPhone 加入仪表 Wi-Fi，在「当前输出」选择「凯越 625X」，再启动 CarPlay。默认连接 `192.168.4.1:8200`，无需扫码。一台实车已确认出画，其他固件和长时间运行仍待测试。 [实车验收记录](docs/凯越仪表实验测试.md#2026-12-01-凯越-625x-实车验收)

### 极核 AE4 MAX2+ 6.2 寸仪表

iPhone 加入仪表 Wi-Fi，选择同名预设，在「当前输出」选择「极核 6.2 寸」。打开极核仪表投屏后启动本机 CarPlay。仪表 IP 默认自动查找，可在「输出设置」关闭后手动填写，原手动地址保留。画面为 1024×480 H.264、最高 25 帧，声音由 iPhone 或蓝牙输出，在手机上操作 CarPlay。

一台仪表已确认正常出画及锁屏后继续更新，其他型号、反复锁屏和长时间使用仍需实测。

AirPlay 视频投放仍为实验功能。当前启动和自动重连可能失败，停止 CarPlay 后接收端可能保留画面。

### 极核 AE2 Pro 5 寸仪表

iPhone 加入仪表 Wi-Fi，开启仪表投屏，在「当前输出」选择「极核 AE2 Pro 5 寸」后启动 CarPlay。IP 在「输出设置」中配置，可自动查找。画面跟随仪表上报尺寸，以 H.264 转码输出，默认 25 FPS。该模式与 SE+ 共用底层输出，但不启用 SE+ 的专属通知应答。已有贡献者单台 AE2 Pro 出画反馈；维护者尚未在本版上对该仪表实测。

### 极核 SE+ 5/5.5 寸仪表

在「当前输出」选择独立的「极核 SE+ 5/5.5 寸」。5/5.5 寸表示这一 Profile 的目标范围，代码共用一套按上报像素尺寸协商的实现，不代表两种物理尺寸已分别完成全面实测。6.2 寸和 SE+ 均默认自动查找仪表 IP，可在「输出设置」关闭后使用原来保存的手动地址。6.2 寸采用独立保留的原版协商和输出，参数仍为 1024×480、25 FPS。

SE+ 可选择 1600×770 全宽或 800×480 兼容画面，以及 25/30/60 FPS。先用 30 FPS 和默认兼容转码，再按需要测试 H.264 直传。直传、持续 60 FPS 和锁屏稳定性尚未完成实机验证。发送帧率不等于仪表刷新率。声音设备可在「设置 → 声音」选择。[实现与验证范围](docs/zeeho-seplus-experimental.md)。

### 九号 7 寸仪表

iPhone 连接仪表 Wi-Fi，在「当前输出」选择「九号 7 寸」。先启动本机 CarPlay，再到九号出行开启投屏导航，并让九号出行留在后台。已在一台七寸仪表上按此顺序确认出画，长时间运行仍待验证。

### 九号 4.3 寸仪表

让 iPhone 加入仪表 Wi-Fi，在「当前输出」选择「九号 4.3 寸」。默认仪表地址为 `192.168.169.1`。支持自动唤醒的车辆可在「车辆配对」按提示配对并选中车辆，再启动本机 CarPlay。若没有配对或唤醒失败，可先启动本机 CarPlay，再到九号出行开启投屏导航并留在后台。黑屏或仪表重启仍请通过诊断日志反馈。

### 九号 5 寸仪表

iPhone 加入仪表 Wi-Fi，选择同名 Wi-Fi 预设，在「当前输出」选择「九号 5 寸」。直接启动本机 CarPlay。若没有画面，保持 CarWithin 运行，在九号出行开启投屏导航。仪表出画后划掉九号出行，再回到 CarWithin。仪表 IP 默认为 `192.168.1.1`，可在「输出设置」修改。声音由 iPhone 或蓝牙输出，触控在手机上操作。

一台仪表已验证正常出画，多次切后台、锁屏后仍继续更新。用户感知延迟约 500–600 毫秒，其他型号仍需实测。

**启动顺序：先在 CarWithin 点「启动本机 CarPlay」，再到九号出行开启投屏导航。** 不要先让九号出行占用投屏端口，再启动 CarWithin。如果提示 `绑定 …:5012 失败：Address already in use (errno 48)`，先停止 CarWithin、退出九号出行投屏导航及其他投屏 App，再按上述顺序重试。这个错误表示手机本地端口被占用；若 Wi-Fi 同时断开，请另附启动日志排查。五寸仪表是否需要保留九号出行会话因型号而异，以实际出画情况为准；七寸及 4.3 寸按各自章节保留后台会话。

### 台铃 4.3 寸

目前针对 **TL-DASH-V2** 仪表，其他型号和固件仍需验证：

1. iPhone 加入仪表的 Wi-Fi，并在「Wi-Fi 与网络」填写对应名称和密码。
2. 在「当前输出」选择「台铃 4.3 寸」。仪表 IP 默认为 `192.168.1.1`，需要时在「输出设置」修改。
3. 开启仪表投屏，退出其他投屏 App，再在 CarWithin 启动本机 CarPlay。主界面连接卡片会显示状态。

仪表画面固定为 480×272、最高 20 FPS。声音由 iPhone 当前的扬声器或蓝牙设备播放；仪表不回传触控，操作在 iPhone 上完成。此模式会自动使用匹配的画面参数，切回其他输出后恢复原设置。

已在本台仪表确认出画和锁屏后恢复更新。锁屏时解码器可能短暂失效，App 会从关键帧重建并继续投屏，切换时可能短暂停顿。持续长播、反复锁屏、异常断网及其他仪表尚未逐项验证。

### 雅迪 5/6/7 寸仪表（实验）

适配使用 `TCP 8888` 控制握手 + `UDP 8889` JPEG 分片协议的雅迪智能仪表（参考最低仪表固件：5 寸 ≥ 1.44、6 寸 ≥ 1.28、7 寸 ≥ 1.94）：

> 首次连接、部分车型的官方 App 前置操作、Wi-Fi 信道查询和两种投屏路径见[适配说明 · 连接操作](docs/yadea-adaptation.md#连接操作)。

1. iOS 不支持 Wi-Fi Direct，需先在系统「设置 → 无线局域网」加入仪表的 AP 热点（`YD…ICM`），并在 CarWithin 的「Wi-Fi 与网络」中保存同一热点名称与密码。如不知道密码，可在「输出设置 → 推算雅迪热点与密码」输入车辆蓝牙 MAC 地址自动推算并保存为 Wi-Fi 预设。
2. 在「当前输出」选择「雅迪 → 雅迪 5/6/7 寸」。仪表 IP 默认为 `192.168.7.1`（留空时自动尝试同网段 `.1`），控制端口 `8888`、画面端口 `8889`。
3. 打开仪表投屏页面后，在 CarWithin 启动本机 CarPlay。分辨率与帧率在连接握手时由仪表自动协商（未返回有效参数时回退 800×480 @ 10 FPS），支持锁屏继续更新、断线重连、自动启动与 BMS 电池卡片叠加。声音由 iPhone 或车辆蓝牙媒体音频输出，操作在 iPhone 上完成。
4. **蓝牙整车遥测**：在「输出设置 → 雅迪」打开「蓝牙整车遥测」，可扫描车辆、从广播提取 MAC、推算热点密码，并读取电量、车速、电压、电流、温度、续航、里程和故障码；支持把骑行数据记录为 CSV 并导出。
5. **屏幕镜像直投**：首页雅迪卡片的「屏幕镜像直投」使用 ReplayKit，把高德/百度电动车导航直接投到仪表，适合 CarPlay 没有两轮车路线的场景。屏幕镜像需要保持手机亮屏；需要锁屏熄屏时用 CarPlay 模式。
6. **安全区避让**：输出设置可选用「全屏避让」，避开仪表顶部状态栏和底部黄色 P 指示，避免遮挡导航文字。

本仓库的雅迪投屏、BLE 遥测和 ReplayKit 镜像移植自 [`korzhao/CarWithin`](https://github.com/korzhao/CarWithin) 的 `main` 分支，对应提交 [`56da6a343cc3617339a135ab5642edbcfdf73a88`](https://github.com/korzhao/CarWithin/commit/56da6a343cc3617339a135ab5642edbcfdf73a88)。本仓库保留了壁纸上传、中文设置整合和输出项迁移，并在合并后重新构建验证。[适配说明](docs/yadea-adaptation.md)。

### 春风 5 寸与 6.2 寸仪表

iPhone 加入仪表 Wi-Fi，在「当前输出」选择对应春风尺寸，开启仪表投屏，再启动 CarPlay。仪表地址在「输出设置」填写；留空会尝试同网段 `.1`，它不一定是真实网关，连接失败时填写实际仪表 IP。春风使用独立 PXC 会话（TCP 10920/10921/10922，10930 探测），画面尺寸按仪表协商并对齐。声音和操作留在 iPhone 或其蓝牙设备。维护者暂无春风仪表，本版连接、出画和后台行为仍需对应设备实测。

</details>

### 蚂蚁 ANT BMS 电池卡片

在「设置 → 电池与 BMS」开启读取并明确选择蓝牙设备。此功能默认关闭，只查询实时数据，不修改电池参数。可显示电量、总压、电流、功率、温度和单体压差，并调整卡片位置、大小、透明度和字段。超过五秒无新有效读数时不再显示旧数据。

卡片显示在手机 CarPlay 预览中，也可合成到九号 4.3／5／7 寸和已支持的极核仪表输出。维护者没有 ANT BMS 硬件，连接、后台与型号兼容性仍需实测。[实现范围](docs/ant-bms-display.md)。

## 反馈、赞赏与贡献者

「设置 → 反馈与建议」打开[问卷星反馈问卷](https://v.wjx.cn/vm/e5IX6eZ.aspx)。诊断日志可从「诊断与实验 → 日志 → 复制日志」取得；提交前自行检查和遮挡无关个人信息。

「关于 → 赞赏与支持」可查看赞赏和开发测试贡献名单，「请我喝杯咖啡」提供支付宝、微信入口。赞赏完全自愿，不影响使用、更新或适配安排。

开发与测试贡献：[yiquchangge1](https://github.com/yiquchangge1)（SE+）、[武汉 / yuliang-shuji](https://github.com/yuliang-shuji)（AE2 Pro）、[Boos4721](https://github.com/Boos4721)（多品牌 BMS、卡片布局、电岭和小哈）、[扫毒单位 / SDDW007](https://github.com/SDDW007)（春风）、[ranchen-love](https://github.com/ranchen-love)（春风 5 寸）、[飞扬大大 / F31C-73BD](https://github.com/F31C-73BD)（极核 AE4i Pro+）。

[ZaNgVVB](https://github.com/ZaNgVVB)（九号 4.3 寸蓝牙配对与自动唤醒适配）、[Margele](https://github.com/Margele)（九号本机车辆配对与自动导航的原始实现）、[chang797](https://github.com/chang797)（九号 4.3 寸心跳、失联停发、低延迟发帧、首帧重试、ANT 通道与实时帧兼容、重连及车辆蓝牙快捷指令）、[idkdnsnsjs](https://github.com/idkdnsnsjs)（自定义 CarPlay 显示区域）、[windinvade](https://github.com/windinvade)（张雪 500RR 25／26 款实验预设）、[ajian862813451](https://github.com/ajian862813451)（ANT BMS 容量显示与极核实车测试）、[yin8086](https://github.com/yin8086)（本田 NS150LA 适配与实车测试）、[gan-jibamao](https://github.com/gan-jibamao)（本田 NS125LA iOS 适配与实车测试）、[zs1211](https://github.com/zs1211)（本田 NS125LA 协议资料）、[DavidPisces](https://github.com/DavidPisces)（画中画关闭后重开与恢复修复）、圖圖🚗📱（首驱仪表适配与实车测试）。

[lnuygah](https://github.com/lnuygah)（本田 NS150GX（25 款）适配与实车测试）、[CoolTian20](https://github.com/CoolTian20)（赛科龙 RT150E 竖屏档位）、[shado1111w](https://github.com/shado1111w)（极核 AE5i Pro 6.2 寸档位）、[xxjtong](https://github.com/xxjtong)（凯越 800X 硬汉仪表适配源码与实车测试）、[qwer2y](https://github.com/qwer2y)（凯越 450RR 曼岛Ⅱ H.264 适配、断线恢复与实车测试）、[jm9h5z47tm-dev](https://github.com/jm9h5z47tm-dev)（极核 AE4i Pro+ 握手修复与 AE6 Pro 车把按键实测）。

Leon（提供 10 个实验仪表档位的适配源码）、[XiAn-JackMa](https://github.com/XiAn-JackMa)（车把音量键映射、自动拨回与春风 150SCF 实测）、[JerryFake](https://github.com/JerryFake)（张雪 820R 仪表适配与实车测试）、[nfx3636245877-dotcom](https://github.com/nfx3636245877-dotcom)（BMS 后台卡片渲染、ANT 回前台重连与实车反馈）。

[kanen321](https://github.com/kanen321)（春风 800MT-X 仪表适配、双通道保活与竖屏画幅）、[silas-zones](https://github.com/silas-zones)（无极 250RR 仪表适配及实车测试图案验证）、[FANpingan](https://github.com/FANpingan)（Android 荣耀 CarLife 转换盒连接修复）。

[Yont502](https://github.com/Yont502)（极核 AE3／AE3i 五寸档位与协议验证）、[zhanxin-xu](https://github.com/zhanxin-xu)（Android 凯越 450RR 曼岛一代、亿连蓝牙和高德完整地图适配）、[lzmdps](https://github.com/lzmdps)（Android OPPO Car+ 的高德完整地图适配）、[zzw757026112-oss](https://github.com/zzw757026112-oss)（CarWithinPro 的 iOS 16 启动时序修复参考）。

## 检查更新与安装新版

- 在「关于 → 检查更新」查看最新版说明；当前已是最新版时也可以查看详情和下载。完整发布说明可展开查看，「版本记录」可查看历史发布。
- App 会在前台空闲时自动检查，成功后间隔 24 小时；失败后 15 分钟再试。发现新版本可选择下载、下次再说或此版本不再提醒。CarPlay 运行期间会延后自动检查，并限制安装包下载。
- 下载完成并校验后弹出系统分享菜单，可交给兼容的签名工具打开，也可以保存到自己选择的文件夹。签名和安装仍需在相应工具中完成，App 不会自行安装 IPA。
- 从 1.0.0 升级时，旧版检查更新会先打开 GitHub 发布页，需要自行下载并签名安装；安装新版后才有上述 App 内下载与分享流程。

## 常见问题

- **一直停在正在连接 CarPlay。** 等待超过约 5 秒后，App 会显示小字提示。可尝试关闭再打开 iPhone 的 Wi-Fi，并确认网络信息正确；该提示不会打断当前启动。
- **网页打不开。** 确认 CarPlay 已启动、局域网接收页已打开、两台设备能互访，并用 App 显示的 HTTP 地址先试。能开 HTTP、HTTPS 提示证书问题时，按上面的步骤在接收设备上配置证书。
- **连接成功但不出画面。** 试用 H.264、较低的分辨率或帧率，也可换浏览器。Redmi K30 5G 的 X 浏览器已实测能播放 HTTP 和 HTTPS。同机的 Chrome 109 曾遇到 H.265 解码失败。若切换网页后出现硬解码器资源不足，重启浏览器再试。
- **网页有画面但没声音。** 检查是否已选「随画面传输（Wi-Fi）」并重新启动 CarPlay。若网页显示「开启声音」，点一下，再检查接收设备的音量。
- **如何查版本或反馈问题。** 在「设置 → 关于」查看版本、检查更新或查看发布记录。反馈问题时请附 iPhone 和接收设备型号、系统、浏览器版本、HTTP/HTTPS、编码和分辨率，以及「设置 → 诊断与实验 → 日志」中相关片段。 [提交问题](https://github.com/xmz28/CarWithin/issues)

## 工作原理与许可

iPhone 通过虚拟配件与本机接收端建立 CarPlay 会话。CarWithin 接收 iOS 生成的画面和声音，并把触控传回系统。开启网页输出后，视频通过 WebSocket 送到接收设备，兼容模式用 MSE，支持时可用 WebCodecs 逐帧解码。

CarWithin 基于 tds-car-kit，完整组合程序按 AGPL-3.0-only 分发。原有 GPL-3.0-or-later 代码及第三方组件保留各自许可，详见 LICENSE 和 THIRD_PARTY_NOTICES.txt。CarLife 实现移植自 [OpenXPlay-Stream](https://github.com/OpenXPlay/OpenXPlay-Stream)，采用 AGPL-3.0-only。协议实现参考了 [PlayPort](https://github.com/youcci/playport)、[DiPlay](https://github.com/shihabal3amri/DiPlay) 与 [xcertplay](https://github.com/shilapi/xcertplay)，并使用 MIT 许可的 [BigInt](https://github.com/attaswift/BigInt)。CarWithin 与 Apple 无官方关联。


## 作者与支持

### ☕ 请我喝杯咖啡

CarWithin 最初是我出于兴趣做的小工具。感谢大家分享自己的使用体验，帮我发现了不少设备兼容和投屏问题。如果它对你有帮助，欢迎请我喝杯咖啡，支持后续的开发、测试和维护。

| 支付宝收款码 | 微信赞赏码 | 抖音关注码 |
| :---: | :---: | :---: |
| <img src="docs/support/alipay.png" alt="支付宝收款码" width="200"> | <img src="docs/support/wechat.png" alt="微信赞赏码" width="200"> | <img src="docs/support/douyin.png" alt="抖音关注码" width="200"> |
| [打开支付宝链接](https://qr.alipay.com/fkx16608y1puemmltuocze0) | [查看微信赞赏码大图](docs/support/wechat.png) | [关注作者（抖音）](https://v.douyin.com/x64M2NbYj0A/) |

赞赏完全自愿，下载、使用和更新照常。点个 Star、分享项目或反馈问题，也都是支持。

[关注作者（抖音）](https://v.douyin.com/x64M2NbYj0A/)

Copyright © 2026 xmz28

---

## Star 趋势

感谢每一位点亮 ⭐ Star 的车友与开发者！

<a href="https://www.star-history.com/?repos=xmz28%2FCarWithin&amp;type=date&amp;legend=top-left">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=xmz28/CarWithin&amp;type=Date&amp;theme=dark&amp;legend=top-left">
    <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=xmz28/CarWithin&amp;type=Date&amp;legend=top-left">
    <img alt="CarWithin Star History Chart" src="https://api.star-history.com/svg?repos=xmz28/CarWithin&amp;type=Date&amp;legend=top-left" width="100%">
  </picture>
</a>
