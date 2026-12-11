# CarWithin

[English](README.en.md) · **简体中文** · [官网与车型查询](https://www.carwithin.top/)

[![Platform: iOS 16.0+](https://img.shields.io/badge/iOS-16.0%2B-blue)](#下载与安装) [![Status: released](https://img.shields.io/badge/status-released-brightgreen)](#快速开始) [![Release](https://img.shields.io/github/v/release/kuanghl/CarWithin?label=release)](https://github.com/kuanghl/CarWithin/releases/tag/v1.0.22)

CarWithin 在同一台 iPhone 上启动、显示和触控本机 CarPlay。你可以直接在 iPhone 上用导航、音乐等 CarPlay 应用，也可以把画面送到同一局域网的车机浏览器、平板、电脑、无线 CarLife 车机或兼容的电动车／摩托车仪表。浏览器与 CarLife 接收支持触控回传。

![CarWithin 连接示意图：iPhone 本机显示，也可输出到浏览器、无线 CarLife、兼容仪表或实验性 AirPlay。](docs/images/carwithin-connections-zh.png)

## 下载与安装

**CarWithin 官方下载入口：** 请从本仓库的 [GitHub Releases](https://github.com/kuanghl/CarWithin/releases) 或 [项目官网](https://www.carwithin.top/#download) 下载。iOS 安装包以本仓库发布页为准；Android 安装包见上游发布页。

### iPhone / iPad

- [从 GitHub Releases 下载](https://github.com/kuanghl/CarWithin/releases/tag/v1.0.22)。当前版本为 **1.0.22（构建 35）**。
- 下载 `CarWithin-1.0.22-unsigned.ipa`，用支持 IPA 的侧载工具按自己的签名方式签名并安装。按设备提示完成开发者信任或开启开发者模式。**覆盖更新时请沿用原来的 Bundle ID 和兼容的签名配置**，以保留 Wi-Fi 预设与车辆记录。
- 最低安装目标为 iOS/iPadOS 16.0，arm64；iOS 15 不支持安装。安装目标降低不等于所有旧系统均已实测，iOS 16.x 的本机 CarPlay、声音和后台行为仍需对应设备验证。实际可用性取决于设备、系统版本和签名方式。CarWithin 使用 iOS 私有接口，系统升级后可能需要重新验证。
- 广播扩展的 Bundle ID 是主 App ID 加 `.TDSCarKitBroadcast`；重新签名时描述文件需要覆盖这个 ID（通配符即可）。
- 未签名 IPA 不含嵌入的 entitlements，重新签名时权限取自你的描述文件。若需要自动读取当前 Wi-Fi 名称，请在 App ID 开启 Access WiFi Information（`com.apple.developer.networking.wifi-info`）。局域网和 Bonjour 使用系统本地网络权限，不需要 multicast entitlement。
- 维护者发布：推送 `v*` 标签（如 `git tag v1.0.22 && git push origin v1.0.22`）会触发 GitHub Actions 构建，并创建同名 Release、上传 `CarWithin-<版本>-unsigned.ipa`。

### Android

[下载 Android 1.1.0 APK](https://github.com/xmz28/CarWithin/releases/download/android-v1.1.0/CarWithin-Android-1.1.0.apk) · [发布说明](https://github.com/xmz28/CarWithin/releases/tag/android-v1.1.0) · [对应源码](https://github.com/xmz28/CarWithin/releases/download/android-v1.1.0/CarWithin-Android-1.1.0-source.zip) · [Android 安装与仪表兼容说明](android/README.md)

- 最低支持 Android 8.0；同机 CarLife 需要手机具备兼容的车联组件。已安装公开版可在「设置 → 关于 → 检查更新」升级。

## 1.0.22 更新

- 合并上游 CarWithin-main 1.1.2（65 个提交）：新增车型预设导入与声明式协议、调试模式、五羊本田 NWT150 Pro 和春风 450MT／450NK／675NK／800NK 高级版等实验档。
- 改善 NWG150 循环重连、无极 250RR 拉帧积压与花屏、春风 800MT-X 竖屏布局，修复艳阳 BMS 辅助读取超时后主数据停更。
- 新增「设置 → 车型预设」，可从本地 `.cwprofile`、GitHub 链接或二维码添加车型；日志页新增调试模式，可查看、导出和清理已存储日志。
- 台铃七寸继续使用持久化编号 61，春风 800MT-X／无极 250RR 保持 63／64，上游新增档位顺延到 65–69，避免覆盖已保存档位。
- 保留雅迪投屏、BLE 遥测、信道查询、前置操作提示和导出／清理二次确认等本地功能。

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

## 三步开始

```mermaid
flowchart LR
    A["1. 签名安装 IPA"] --> B["2. 加入 Wi-Fi 并启动 CarPlay"]
    B --> C{"3. 选择输出目标"}
    C -->|"只在手机用"| D["本机 CarPlay（触控 / 全屏 / 画中画）"]
    C -->|"平板 / 电脑 / 车机网页"| E["浏览器（HTTP 9888 / HTTPS 9889）"]
    C -->|"车机互联"| F["无线 CarLife / CarLink（实验）"]
    C -->|"两轮仪表"| G["选择车型档位并连仪表热点"]
```

| 我想…… | 「设置 → 当前输出」选 | 成功标志 | 对应说明 |
| --- | --- | --- | --- |
| 只在 iPhone 上用 | 无需切换 | 主界面显示「正在显示 CarPlay」 | [快速开始](#快速开始) |
| 投到平板、电脑、车机浏览器 | 浏览器 | 网页出画并可触控 | [浏览器的 HTTP、HTTPS 与声音](#浏览器的-httphttps-与声音) |
| 投到无线 CarLife 车机 | CarLife | 车机出画并可触控 | [其他输出方式](#其他输出方式) |
| 投到电动车 / 摩托车仪表 | 对应车型档位 | 仪表出画，连接卡片显示正在投屏 | [兼容车型与仪表速查](#兼容车型与仪表速查) |

> 任何模式都要求运行 CarWithin 的 iPhone **先加入一个 Wi-Fi**（无需互联网；仪表投屏通常直接连仪表自身发出的 Wi-Fi 热点）。


## 快速开始

1. **在 iPhone 上用 CarPlay**：打开 CarWithin，在「Wi-Fi 与网络」保存当前 Wi-Fi 名称与密码（开放网络可勾选无密码；多网络可在「Wi-Fi 预设」一键切换），点「启动 CarPlay」。出画后可直接触控或切换全屏。
2. **用另一台设备浏览器接收**：在「设置 → 当前输出」选「浏览器」，在「输出设置」打开「局域网接收页」。两台设备接入同一 Wi-Fi，启动 CarPlay 后在接收端浏览器访问 App 显示的 HTTP 地址（本机 Safari 也可点「在本机浏览器打开」）。
3. **后台与锁屏继续运行**：在 iPhone 系统「设置 → 通用 → CarPlay → CarWithin」开启「锁定时允许 CarPlay」。设置首页「后台与画中画」默认在离开 App 时自动开启画中画；也支持通过系统「快捷指令」启停投屏。
4. **停止共享**：局域网接收页目前没有登录校验，能访问该地址的设备均可观看与触控；请仅在可信网络使用，用完及时停止 CarPlay。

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
| HTTP | 首次连接、排查网络，或浏览器使用 MSE 兼容播放 | `9888` |
| HTTPS | 浏览器支持 WebCodecs，希望获得更低画面延迟 | `9889` |

- **配置低延迟 HTTPS**：先在**接收设备**打开 HTTP 接收页，点击「配置 HTTPS」，核对 iPhone 日志中的证书指纹后按页面引导安装并信任本地根证书（iOS 描述文件需在「证书信任设置」开启完全信任，Android 安装为 CA 证书）。需要使用 `sslip.io` 或 `DuckDNS` + 外部 P12 证书时，详见 [HTTPS 地址与证书配置](HTTPS-SETUP.md)。
- **声音输出**：「由 iPhone 输出」（默认）走手机扬声器或已连接的车机／耳机蓝牙；「随画面传输（Wi-Fi）」在设置切换并重启 CarPlay 后由浏览器播放伴音（若被浏览器拦截自动播放，点网页「开启声音」；通话和 Siri 仍留在 iPhone）。
- **画面与车辆按钮**：默认「跟随车机」按首个连接浏览器窗口自动匹配分辨率；若车机拉伸、黑屏或卡顿，可在「设置 → 画面」改用固定分辨率、30 FPS 和 H.264，也可按输出单独调整「CarPlay 显示区域」边距。在「设置 → 车辆名称与按钮」可自定义主屏车辆图标（全屏时点该图标可退出）。

## 其他输出方式

- **无线 CarLife**：车机与 iPhone 连同一 Wi-Fi → CarWithin 选 `CarLife`（IP 留空自动发现） → 打开车机 CarLife → 启动本机 CarPlay。支持画面（最高 H.264 1080p@30）与触控，声音走蓝牙。
- **CarLink（实验）**：适用于在当前 Wi-Fi 开放 ICCOA CarLink 会话的车机，按提示输入车机六位配对码；详见 [CarLink 直连与构建说明](docs/carlink-direct.md)。
- **AirPlay（实验）**：选择 `AirPlay` 启动并等待画面就绪后，在主界面连接卡片点 AirPlay 图标选择同网接收端（画面有缓冲，操作和声音留在 iPhone；启动重连可能失败，停止后接收端可能保留末帧）。
- **多品牌 BMS 电池卡片（可选）**：在「设置 → 电池与 BMS」开启并明确选择蓝牙保护板／电量计（默认关闭，严格只读，5 秒无新数据自动隐藏旧值）。卡片显示在本机预览中，也可合成到九号 4.3／5／7 寸与已支持的极核仪表视频流，或显示于实时活动。详见 [ANT BMS 显示说明](docs/ant-bms-display.md) 与 [多品牌 BMS 说明](docs/multibrand-bms.md)。

## 兼容车型与仪表速查

各车型的完整分步连接顺序、端口说明与限制请见 **[各车型仪表连接步骤与实测说明](docs/dashboards/README.md)**。你也可以在「设置 → 车型预设」导入第三方 `.cwprofile` 预设包（详见 [车型预设包规范](docs/vehicle-presets.md) 与 [`Examples/VehiclePresets`](Examples/VehiclePresets)）。

> 标有「实验档」表示尚缺少该档位的实车出画记录，或持续稳定性仍待实车复测。下表与[官网车型查询](https://www.carwithin.top/#compatibility)均由 [`docs/data/vehicles.json`](docs/data/vehicles.json) 同源生成。

<!-- BEGIN VEHICLE_TABLE -->
| 品牌 / 车型与尺寸 | 状态 | 连接方式与默认 IP | 官方 App 配合 | 最低版本 | 说明与文档 |
| --- | --- | --- | --- | --- | --- |
| **九号** · 4.3 寸、5 寸仪表 | 实车验证 | 仪表 Wi-Fi（UDP）+ 可选蓝牙唤醒（IP：5寸 192.168.1.1 / 4.3寸 192.168.169.1） | 蓝牙配对后免官方 App；否则先开 CarWithin 再开九号出行 | `v1.0.9+` | 已验证锁屏更新与离车后自动恢复投屏；4.3／5／7 寸分别保存配对记录，支持合成 BMS 电池卡片。 [连接步骤](docs/dashboards/README.md#九号-43-寸5-寸与-7-寸仪表) |
| **九号** · 7 寸仪表 | 实车出画 | 仪表 Wi-Fi（KCP/UDP 5012）（IP：192.168.1.1） | 先开 CarWithin，再开九号出行投屏并留后台 | `v1.0.5+` | 单台七寸仪表已确认出画，1.0.11 改善回连，支持合成 BMS 电池卡片；长时间运行仍待实测。 [连接步骤](docs/dashboards/README.md#九号-43-寸5-寸与-7-寸仪表) |
| **台铃** · 4.3 寸（TL-DASH-V2） | 实车验证 | 仪表 Wi-Fi（PXC JPEG）（IP：192.168.1.1） | 无需（需退出其他投屏 App） | `v1.0.5+` | 480×272 最高 20 FPS，已确认实车出画、锁屏恢复与仪表自动启动。 [连接步骤](docs/dashboards/README.md#台铃-43-寸与-7-寸仪表) |
| **台铃** · 7 寸仪表 | 实验档 | 仪表 Wi-Fi（PXC）（IP：自动查找 / 192.168.1.1） | 无需（需退出其他投屏 App） | `v1.0.11+` | 1.0.11 新增独立台铃 7 寸实验档，待实车验证。 [连接步骤](docs/dashboards/README.md#台铃-43-寸与-7-寸仪表) |
| **极核** · AE4 MAX2+ 6.2 寸 | 实车验证 | 仪表 Wi-Fi（独立原版 PXC H.264）（IP：自动查找（可改手动）） | 无需（不出画时可用极核 App 辅助唤醒后划掉） | `v1.0.4+` | 1024×480 最高 25 FPS，已确认实车出画、锁屏继续更新及 BMS 电池卡片合成。 [连接步骤](docs/dashboards/README.md#极核全系仪表) |
| **极核** · AE6 Pro、AE4i Pro+、AE5i / AE5i Pro（6.2 寸） | 已有适配 | 仪表 Wi-Fi（PXC H.264 2048×968 协商）（IP：自动查找（可改手动）） | 无需（退出极核官方投屏） | `v1.0.10+` | AE6 Pro 支持车把按键透传；1.0.8 修复 AE4i Pro+ 早期断连，1.0.11 修正 AE5i Pro 初始画布。 [按键与协议](docs/zeeho-ae6-handlebar-keys.md) |
| **极核** · AE2 Pro 5 寸、SE+ 5/5.5 寸 | 实车出画 | 仪表 Wi-Fi（PXC H.264）（IP：自动查找 / 192.168.0.1） | 无需（退出极核官方投屏） | `v1.0.5+` | 已有贡献者单台实车出画反馈；SE+ 支持 1600×770 或 800×480 画布及可选直传实验开关。 [实现范围](docs/zeeho-seplus-experimental.md) |
| **极核** · AE3 / AE3i 5 寸 | 实验档 | 仪表 Wi-Fi（PXC H.264）（IP：自动查找） | 无需（退出极核官方投屏） | `v1.0.11+` | 1.0.11 新增五寸实验档位，持续运行与锁屏恢复待更多实车测试。 [连接步骤](docs/dashboards/README.md#极核全系仪表) |
| **凯越** · 800X 硬汉、625X | 实车出画 | 仪表 Wi-Fi（800X 硬汉 H.264 / 625X Yunmo JPEG）（IP：800X硬汉 192.168.13.1 / 625X 192.168.4.1） | 无需（800X 硬汉启动后按仪表 ESC 键进投屏页） | `v1.0.9+` | 800X 硬汉（592×800 竖屏）与 625X（640×480 免扫码）均已有实车出画记录。 [实测记录](docs/凯越仪表实验测试.md) |
| **凯越** · 450RR 曼岛Ⅱ（原厂 TFT H.264 档） | 实车出画 | 仪表 Wi-Fi（TCP 11111 / 11113）（IP：192.168.13.1） | 无需（需先彻底退出凯越官方 App） | `v1.0.10+` | 640×352 H.264 档已有车主实车出画验证，1.0.10 改善断线自动恢复。 [测试指南](docs/凯越450RR曼岛II-测试与交付.md) |
| **凯越** · 450 Rally、450R 曼岛一代、800X 旅行版（23/24 款）、450RR 高性能版、650 | 实验档 | ThinkerRide（蓝牙配对 + Wi-Fi）/ EasyConn / Erya（IP：同网段 .1（按档位自动推断）） | 无需（需退出原厂 App；450 Rally/450R 需长按仪表向上键） | `v1.0.8+` | 按不同仪表方案分别保留独立实验档位，待对应年款实车验证。 [适配记录](docs/凯越450RR曼岛一代-适配与试错记录.md) |
| **本田** · NS150LA、NS150GX（25 款）、NS125LA ABS 5 寸 TFT | 实车出画 | 仪表热点 Wi-Fi（EasyConn / PXC H.264）（IP：NS125LA 192.168.13.1 / 其余同网段 .1（如 192.168.49.1）） | 无需（必须先强退「新大洲本田」App 释放端口） | `v1.0.8+` | 三款均已有贡献者实车出画记录；NS125LA 仅限 ABS 版 5 寸 TFT（CBS 普通液晶屏不支持）。 [适配记录](docs/ns125la-adaptation.md) |
| **五羊本田** · NWG150 | 实验档 | 仪表热点 Wi-Fi（NWG150- 开头，PXC H.264）（IP：同网段 .1） | 无需（需结束五羊本田 App 投屏） | `v1.0.10+` | 1024×600 源画布。1.1.2 修复通道确认缺失引起的循环重连。 [连接步骤](docs/dashboards/README.md#本田与赛科龙等踏板车型) |
| **五羊本田** · NWT150 Pro（2025 款）7 寸 | 实验档 | 仪表 Wi-Fi（EasyConn／PXC H.264）（IP：自动查找） | 无需（需结束五羊本田 App 投屏） | `v1.1.2+` | 1024×608 源画布。支持控制确认、时间应答和重连后请求关键帧。 [连接步骤](docs/dashboards/README.md#本田与赛科龙等踏板车型) |
| **赛科龙** · RT150E（宗申 RT1E 5 寸竖屏 TFT） | 实车出画 | 仪表热点 Wi-Fi（ZS_xxxx，PXC 480×720 竖屏）（IP：同网段 .1 / mDNS 自动发现） | 无需（需强退赛科龙 App，仪表停在二维码页约 10 秒） | `v1.0.8+` | 1.0.8 新增 480×720@24 竖屏档位，贡献者已确认出画。 [连接步骤](docs/dashboards/README.md#本田与赛科龙等踏板车型) |
| **张雪** · 820R（已有适配）、500RR 25/26 款（实验） | 已有适配 | 仪表热点 Wi-Fi（820R EYLink TCP 11111/11113）（IP：820R 192.168.43.1 / 500RR 192.168.13.1 或 21.1） | 无需（加入 iteAP 热点后直接启动） | `v1.0.10+` | 1.0.10 新增 820R 档位（贡献者实车适配）；500RR 25/26 款仍为实验预设。 [协议说明](docs/ZXMOTO-EYLINK-PROTOCOL.md) |
| **春风** · 5 寸、6.2 寸仪表 | 已有适配 | 仪表 Wi-Fi（独立 PXC TCP 10920–10922 + 10930 探测）（IP：同网段 .1（失败请填真实 IP）） | 无需（退出春风官方投屏） | `v1.0.5+` | 支持按仪表尺寸协商、断线重试与超时后自动启动；不同车型固件仍需逐台核验。 [连接步骤](docs/dashboards/README.md#春风-5-寸62-寸与-800mt-x) |
| **春风** · 800MT-X（竖屏）、700MT-ADV、800MT、675SRR、500SR | 实验档 | 仪表 Wi-Fi（EasyConn / PXC H.264）（IP：800MT-X 192.168.49.1 / 其余 mDNS 或 .1） | 无需（彻底退出春风 App；800MT-X 支持在设置页扫仪表二维码导 Wi-Fi） | `v1.1.0+` | 800MT-X 在 1.1.2 调整为 672×1104 源画布，并按仪表协商尺寸输出。675SRR 部分固件受 Wi-Fi Direct 限制。 [800MT-X 说明](docs/cfmoto-800mtx-adaptation.md) |
| **钱江** · 26 款赛 600RS 竞技版（已出画），SRT550、赛 450 / 骁 650（实验） | 实车出画 | 仪表 Wi-Fi（EasyConn / PXC H.264）（IP：mDNS 自动发现 / 同网段 .1） | 无需（退出钱江原厂互联 App） | `v1.0.8+` | 26 款赛 600RS 竞技版为非实验档位；SRT550 与赛 450 / 骁 650 仍标实验档待实车验证。 [连接步骤](docs/dashboards/README.md#其他跨骑与拉力车型实验档) |
| **豪爵** · UFR150 VVL | 实验档 | 仪表 Wi-Fi（PXC H.264 800×384）（IP：mDNS 自动发现 / 同网段 .1） | 无需（退出原厂互联 App） | `v1.0.10+` | 1.0.10 通过手机兼容性检查（原作者曾实车投出 800×384），持续导航与恢复待长测。 [适配记录](docs/ufr150vvl-adaptation.md) |
| **无极** · 250RR、DS800X、SR150C | 实验档 | 仪表 Wi-Fi（EasyConn / PXC H.264）（IP：自动查找 / 同网段 .1） | 无需（250RR 在仪表互联页选苹果模式） | `v1.1.0+` | 250RR 已有实车出画反馈，1.1.2 调整拉帧积压及重复送帧。 [连接步骤](docs/dashboards/README.md#其他跨骑与拉力车型实验档) |
| **贝纳利** · 552X（24 / 24测试2 / 25 / 26 款）、TRK 502/702/702X | 实验档 | 仪表 Wi-Fi（EasyConn / Legacy PXC H.264）（IP：552X 192.168.0.1 / TRK 同网段 .1） | 无需（退出原厂互联 App） | `v1.0.11+` | 1.0.11 修正 552X 24 款通用档初始画布，另提供 EasyConn legacy 档位供对照测试。 [552X 说明](docs/benelli-552x.md) |
| **升仕 / 莫里尼** · 升仕 150D、368E、368G、703RR；莫里尼 X-Cape 1200 | 实验档 | 仪表 Wi-Fi（升仕 EasyConn H.264 / 莫里尼 Yunmo JPEG）（IP：150D 192.168.13.1 / 莫里尼 192.168.4.1 / 其余 .1） | 无需（结束原厂投屏 App） | `v1.0.11+` | 1.0.11 新增升仕 150D 实验档；各车型及车把控制仍待实车验证。 [连接步骤](docs/dashboards/README.md#其他跨骑与拉力车型实验档) |
| **首驱** · 4.3 寸、5 寸（H.264 / JPEG）、6.2 寸 | 实验档 | 仪表热点 Wi-Fi（DIRECT-WJMT_ / SQ_，TCP 10710/10920）（IP：同网段 .1（失败填写真实 IP）） | 无需 | `v1.0.9+` | 480×208 曾有单台出画反馈；5 寸提供 H.264 与 JPEG 双实验档，1.0.11 改善断线处理，持续稳定性待复测。 [协议与说明](docs/首驱仪表适配-20261127.md) |
| **雅迪** · 5／6／7 寸仪表 | 实验档 | 仪表 Wi-Fi（TCP 8888 控制 + UDP 8889 JPEG）（IP：192.168.7.1（留空自动尝试同网段 .1）） | 部分车型先用官方 App 导航投屏一次，再断开重连仪表 Wi-Fi | `v1.0.11+` | 支持 BLE 遥测、信道查询、屏幕镜像与安全区避让；实车验证仍待补全。 [适配说明](docs/yadea-adaptation.md#连接操作) |
| **外部预设** · 第三方 .cwprofile 车型预设包 | 可扩展 | 复用内置引擎或声明式 TCP/UDP 协议模板（IP：由预设包声明） | 依具体车型预设而定 | `v1.1.1+` | 在「设置 → 车型预设」从文件、GitHub 链接或二维码导入，无需重编译 App，已在九号 5 寸实车验证声明式出画。 [预设包规范](docs/vehicle-presets.md) |
<!-- END VEHICLE_TABLE -->

## 常见问题与检查更新

- **一直停在「正在连接 CarPlay」**：等待约 5 秒后会出现提示；检查所连 Wi-Fi 与保存的名称密码是否一致，可开关一次 iPhone Wi-Fi 后重试。若提示本地网络权限，到系统「设置 → 隐私与安全性 → 本地网络」开启 CarWithin。
- **网页打不开或连接后黑屏**：确认 CarPlay 已启动且「局域网接收页」已开启，两台设备同网互访，先试 HTTP 地址；黑屏或卡顿时在「设置 → 画面」改用 H.264、固定较低分辨率和 30 FPS，或更换浏览器（出现硬解码器资源不足时重启浏览器）。
- **网页有画面没声音**：确认已在「设置 → 声音」选「随画面传输（Wi-Fi）」并重启了 CarPlay，点网页上的「开启声音」并检查接收端音量。
- **仪表不出画面**：确认 iPhone 已连仪表热点、选对车型档位、仪表处于互联页且未被原厂或其他投屏 App 抢占端口；按 [分车型连接步骤](docs/dashboards/README.md) 的启动顺序重试，自动查找失败时在「输出设置」填写仪表真实 IP。
- **提示 `绑定 …:5012 失败：Address already in use (errno 48)`**：手机本地端口被占用。停止 CarWithin，彻底退出九号出行投屏导航及其他投屏 App，再按「先启动 CarWithin、后开官方 App」重试。
- **检查更新与反馈问题**：「设置 → 关于 → 检查更新」支持查看更新、下载校验 IPA 并通过系统分享交给签名工具覆盖安装（App 前台空闲每 24 小时自动检查，CarPlay 运行期间自动延后）。反馈可通过「设置 → 反馈与建议」填写[问卷星问卷](https://v.wjx.cn/vm/e5IX6eZ.aspx)或提交 [GitHub Issues](https://github.com/xmz28/CarWithin/issues)，请附设备型号、系统版本、输出方式与「诊断与实验 → 日志」相关片段（提交前自行遮挡无关个人信息）。

## 工作原理、贡献者与许可

iPhone 通过虚拟配件与本机接收端建立 CarPlay 会话，CarWithin 接收 iOS 生成的音视频并将触控与按键回传系统；网页输出通过 WebSocket 推送 fMP4（MSE）或裸帧（WebCodecs）。源码编译与调试详见 [SOURCE-BUILD.md](SOURCE-BUILD.md)。

CarWithin 基于 `tds-car-kit`，完整组合程序按 **AGPL-3.0-only** 分发；原有 GPL-3.0-or-later 代码及第三方组件保留各自许可，详见 [LICENSE](LICENSE) 与 [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt)。CarLife 实现移植自 [OpenXPlay-Stream](https://github.com/OpenXPlay/OpenXPlay-Stream)（AGPL-3.0-only），协议实现参考了 [PlayPort](https://github.com/youcci/playport)、[DiPlay](https://github.com/shihabal3amri/DiPlay) 与 [xcertplay](https://github.com/shilapi/xcertplay)，并使用 MIT 许可的 [BigInt](https://github.com/attaswift/BigInt)。CarWithin 与 Apple 无官方关联。

「关于 → 赞赏与支持」可查看赞赏与开发测试贡献名单（赞赏完全自愿，不影响功能、更新或适配安排）：

<details>
<summary>展开查看开发与测试贡献者鸣谢</summary>

开发与测试贡献：[yiquchangge1](https://github.com/yiquchangge1)（SE+）、[武汉 / yuliang-shuji](https://github.com/yuliang-shuji)（AE2 Pro）、[Boos4721](https://github.com/Boos4721)（多品牌 BMS、卡片布局、电岭和小哈）、[扫毒单位 / SDDW007](https://github.com/SDDW007)（春风）、[ranchen-love](https://github.com/ranchen-love)（春风 5 寸）、[飞扬大大 / F31C-73BD](https://github.com/F31C-73BD)（极核 AE4i Pro+）。

[ZaNgVVB](https://github.com/ZaNgVVB)（九号 4.3 寸蓝牙配对与自动唤醒适配）、[Margele](https://github.com/Margele)（九号本机车辆配对与自动导航的原始实现）、[chang797](https://github.com/chang797)（九号 4.3 寸心跳、失联停发、低延迟发帧、首帧重试、ANT 通道与实时帧兼容、重连及车辆蓝牙快捷指令）、[idkdnsnsjs](https://github.com/idkdnsnsjs)（自定义 CarPlay 显示区域）、[windinvade](https://github.com/windinvade)（张雪 500RR 25／26 款实验预设）、[ajian862813451](https://github.com/ajian862813451)（ANT BMS 容量显示与极核实车测试）、[yin8086](https://github.com/yin8086)（本田 NS150LA 适配与实车测试）、[gan-jibamao](https://github.com/gan-jibamao)（本田 NS125LA iOS 适配与实车测试）、[zs1211](https://github.com/zs1211)（本田 NS125LA 协议资料）、[DavidPisces](https://github.com/DavidPisces)（画中画关闭后重开与恢复修复）、圖圖🚗📱（首驱仪表适配与实车测试）。

[lnuygah](https://github.com/lnuygah)（本田 NS150GX（25 款）适配与实车测试）、[CoolTian20](https://github.com/CoolTian20)（赛科龙 RT150E 竖屏档位）、[shado1111w](https://github.com/shado1111w)（极核 AE5i Pro 6.2 寸档位）、[xxjtong](https://github.com/xxjtong)（凯越 800X 硬汉仪表适配源码与实车测试）、[qwer2y](https://github.com/qwer2y)（凯越 450RR 曼岛Ⅱ H.264 适配、断线恢复与实车测试）、[jm9h5z47tm-dev](https://github.com/jm9h5z47tm-dev)（极核 AE4i Pro+ 握手修复与 AE6 Pro 车把按键实测）。

Leon（提供 10 个实验仪表档位的适配源码）、[XiAn-JackMa](https://github.com/XiAn-JackMa)（车把音量键映射、自动拨回与春风 150SCF 实测）、[JerryFake](https://github.com/JerryFake)（张雪 820R 仪表适配与实车测试）、[nfx3636245877-dotcom](https://github.com/nfx3636245877-dotcom)（BMS 后台卡片渲染、ANT 回前台重连与实车反馈）。

[kanen321](https://github.com/kanen321)（春风 800MT-X 仪表适配、双通道保活与竖屏画幅）、[silas-zones](https://github.com/silas-zones)（无极 250RR 仪表适配及实车测试图案验证）、[FANpingan](https://github.com/FANpingan)（Android 荣耀 CarLife 转换盒连接修复）。

[Yont502](https://github.com/Yont502)（极核 AE3／AE3i 五寸档位与协议验证）、[zhanxin-xu](https://github.com/zhanxin-xu)（Android 凯越 450RR 曼岛一代、亿连蓝牙和高德完整地图适配）、[lzmdps](https://github.com/lzmdps)（Android OPPO Car+ 的高德完整地图适配）、[zzw757026112-oss](https://github.com/zzw757026112-oss)（CarWithinPro 的 iOS 16 启动时序修复参考）。

</details>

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
