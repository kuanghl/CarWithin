import SwiftUI
import UIKit

/// Shared session status published by the Yadea output so the SwiftUI entry
/// page mirrors what the meter link is doing without reaching into UIKit.
final class YadeaSessionStatus: ObservableObject {
    enum Phase: Equatable {
        case idle
        case connecting
        case streaming
    }

    static let shared = YadeaSessionStatus()

    @Published var phase: Phase = .idle
    @Published var detail = CWL("未连接仪表")
    @Published var canvas: String?

    func publish(_ phase: Phase, _ detail: String) {
        DispatchQueue.main.async {
            self.phase = phase
            self.detail = detail
        }
    }

    func publishCanvas(_ text: String) {
        DispatchQueue.main.async { self.canvas = text }
    }
}

/// DeepSeek 风格主题：大量留白、单一品牌蓝、细描边卡片。
private enum YadeaTheme {
    static let blue = Color(red: 0x4D / 255, green: 0x6B / 255, blue: 0xFE / 255)
    static let ink = Color(red: 0x1B / 255, green: 0x1F / 255, blue: 0x27 / 255)
    static let inkSecondary = Color(red: 0x5C / 255, green: 0x62 / 255, blue: 0x70 / 255)
    static let inkTertiary = Color(red: 0x9A / 255, green: 0xA0 / 255, blue: 0xAC / 255)
    static let background = Color(red: 0xF7 / 255, green: 0xF8 / 255, blue: 0xFA / 255)
    static let card = Color.white
    static let hairline = Color(red: 0xEC / 255, green: 0xEE / 255, blue: 0xF2 / 255)
}

/// 雅迪入口页：作为 CarWithin 设置里的一个页面打开，不替换 App 主界面。
struct YadeaRootView: View {
    var openConsole: (_ autoStart: Bool) -> Void

    var body: some View {
        TabView {
            YadeaHomeTab(openConsole: openConsole)
                .tabItem { Label(CWL("首页"), systemImage: "house.fill") }
            YadeaMeterTab()
                .tabItem { Label(CWL("仪表"), systemImage: "scooter") }
            YadeaSkinTab()
                .tabItem { Label(CWL("壁纸"), systemImage: "paintpalette.fill") }
            YadeaSettingsTab(openConsole: openConsole)
                .tabItem { Label(CWL("设置"), systemImage: "gearshape.fill") }
        }
        .tint(YadeaTheme.blue)
    }
}

private struct YadeaCard<Content: View>: View {
    var content: Content

    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(YadeaTheme.card)
            .cornerRadius(16)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(YadeaTheme.hairline, lineWidth: 1))
    }
}

private struct YadeaBadge: View {
    var text: String
    var color: Color

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text).font(.system(size: 12, weight: .semibold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(color.opacity(0.12))
        .clipShape(Capsule())
    }
}

private struct YadeaRow: View {
    var icon: String
    var title: String
    var detail: String
    var trailing: String?

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10).fill(YadeaTheme.blue.opacity(0.1))
                Image(systemName: icon).font(.system(size: 15)).foregroundColor(YadeaTheme.blue)
            }
            .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundColor(YadeaTheme.ink)
                Text(detail).font(.system(size: 12)).foregroundColor(YadeaTheme.inkTertiary)
            }
            Spacer(minLength: 8)
            if let trailing {
                Text(trailing).font(.system(size: 13)).foregroundColor(YadeaTheme.inkTertiary)
            }
        }
        .padding(.vertical, 13)
    }
}

// MARK: - 首页

private struct YadeaHomeTab: View {
    var openConsole: (_ autoStart: Bool) -> Void
    @ObservedObject private var status = YadeaSessionStatus.shared
    @AppStorage("yadeaAddress") private var address = YadeaProtocol.defaultAddress

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(CWL("雅迪智能屏")).font(.system(size: 24, weight: .bold)).foregroundColor(YadeaTheme.ink)
                Text(CWL("仪表 · CarPlay 投屏")).font(.system(size: 13)).foregroundColor(YadeaTheme.inkTertiary)

                YadeaCard {
                    Group {
                        switch status.phase {
                        case .idle: YadeaBadge(text: CWL("未连接仪表"), color: .gray)
                        case .connecting: YadeaBadge(text: CWL("连接中"), color: YadeaTheme.blue)
                        case .streaming: YadeaBadge(text: CWL("投屏中"), color: .green)
                        }
                    }
                    Text(statusTitle).font(.system(size: 21, weight: .bold)).foregroundColor(YadeaTheme.ink)
                        .padding(.top, 12)
                    Text(statusDetail).font(.system(size: 13)).foregroundColor(YadeaTheme.inkSecondary)
                        .padding(.top, 6).lineSpacing(3)

                    Button {
                        openConsole(status.phase != .streaming)
                    } label: {
                        Text(status.phase == .streaming ? CWL("打开控制台") : CWL("开始投屏"))
                            .font(.system(size: 16, weight: .semibold))
                            .frame(maxWidth: .infinity).frame(height: 50)
                            .foregroundColor(.white)
                            .background(YadeaTheme.blue)
                            .cornerRadius(14)
                    }
                    .padding(.top, 18)
                    Button {
                        openConsole(false)
                    } label: {
                        Text(CWL("返回 CarWithin 主界面"))
                            .font(.system(size: 16, weight: .semibold))
                            .frame(maxWidth: .infinity).frame(height: 50)
                            .foregroundColor(YadeaTheme.ink)
                            .background(YadeaTheme.card)
                            .cornerRadius(14)
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(YadeaTheme.hairline, lineWidth: 1))
                    }
                    .padding(.top, 10)
                }
                .padding(.top, 10)

                YadeaCard {
                    YadeaRow(icon: "scooter", title: CWL("当前仪表"), detail: address, trailing: nil)
                    Divider()
                    YadeaRow(icon: "wifi", title: CWL("Wi-Fi"), detail: CWL("设置 → Wi-Fi 加入 YD…ICM"), trailing: nil)
                    Divider()
                    YadeaRow(icon: "paintpalette", title: CWL("壁纸"), detail: CWL("在「壁纸」页选图上传"), trailing: nil)
                }

                Text(CWL("CarPlay 由本机运行，画面经 Wi-Fi 发往仪表。\n骑行时请勿操作手机。"))
                    .font(.system(size: 11)).foregroundColor(YadeaTheme.inkTertiary)
                    .frame(maxWidth: .infinity).multilineTextAlignment(.center)
                    .padding(.top, 6)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(YadeaTheme.background.ignoresSafeArea())
    }

    private var statusTitle: String {
        switch status.phase {
        case .idle: return CWL("连接你的仪表")
        case .connecting: return CWL("正在建立仪表连接")
        case .streaming: return CWL("正在投屏")
        }
    }

    private var statusDetail: String {
        if status.phase == .streaming, let canvas = status.canvas {
            return "\(canvas)\n\(status.detail)"
        }
        if status.phase != .idle { return status.detail }
        return CWL("① 打开仪表投屏开关\n② iPhone 加入仪表 Wi-Fi\n③ 点「开始投屏」")
    }
}

// MARK: - 仪表

private struct YadeaMeterTab: View {
    @AppStorage("yadeaAddress") private var address = YadeaProtocol.defaultAddress
    @ObservedObject private var status = YadeaSessionStatus.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                YadeaCard {
                    YadeaRow(icon: "scooter", title: CWL("雅迪仪表"),
                             detail: CWL("JPEG 投屏 · 10 FPS · TCP 8888 / UDP 8889"), trailing: nil)
                    Divider()
                    HStack {
                        Text(CWL("目标地址")).font(.system(size: 15, weight: .semibold)).foregroundColor(YadeaTheme.ink)
                        Spacer()
                        TextField(YadeaProtocol.defaultAddress, text: $address)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.system(size: 14)).foregroundColor(YadeaTheme.inkSecondary)
                            .frame(width: 130)
                    }
                    .padding(.vertical, 13)
                }
                YadeaCard {
                    YadeaRow(icon: "photo", title: CWL("分辨率跟随仪表上报"),
                             detail: status.canvas ?? CWL("连接后显示"), trailing: nil)
                    Divider()
                    YadeaRow(icon: "speedometer", title: CWL("帧率"),
                             detail: CWL("10 FPS（实时画面）"), trailing: nil)
                }
                Text(CWL("仪表尺寸以 0x20 握手为准，5 寸常见 800×480，6 寸常见 1024×600。"))
                    .font(.system(size: 12)).foregroundColor(YadeaTheme.inkTertiary)
                    .padding(.horizontal, 4)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(YadeaTheme.background.ignoresSafeArea())
    }
}

// MARK: - 壁纸

private struct YadeaSkinTab: View {
    @AppStorage("yadeaAddress") private var address = YadeaProtocol.defaultAddress
    @State private var showingUploader = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                YadeaCard {
                    YadeaRow(icon: "photo", title: CWL("仪表壁纸"),
                             detail: CWL("按仪表画布缩放，建议横图"), trailing: nil)
                    Divider()
                    YadeaRow(icon: "scooter", title: CWL("目标仪表"), detail: address, trailing: nil)
                }
                Button {
                    showingUploader = true
                } label: {
                    Text(CWL("选择图片并上传"))
                        .font(.system(size: 16, weight: .semibold))
                        .frame(maxWidth: .infinity).frame(height: 50)
                        .foregroundColor(.white)
                        .background(YadeaTheme.blue)
                        .cornerRadius(14)
                }
                Text(CWL("上传前请先停止投屏。仪表要求 JPEG 时发送 JPEG；要求杰理 RLE 时按 JL 图像格式编码。"))
                    .font(.system(size: 12)).foregroundColor(YadeaTheme.inkTertiary)
                    .lineSpacing(3)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(YadeaTheme.background.ignoresSafeArea())
        .sheet(isPresented: $showingUploader) {
            YadeaWallpaperSheet(address: address)
        }
    }
}

/// 在 SwiftUI 里承载现有的 UIKit 壁纸上传页。
private struct YadeaWallpaperSheet: UIViewControllerRepresentable {
    var address: String

    func makeUIViewController(context: Context) -> UINavigationController {
        UINavigationController(rootViewController: YadeaWallpaperViewController(address: address))
    }

    func updateUIViewController(_ controller: UINavigationController, context: Context) {}
}

// MARK: - 设置

private struct YadeaSettingsTab: View {
    var openConsole: (_ autoStart: Bool) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                YadeaCard {
                    Button { openConsole(false) } label: {
                        YadeaRow(icon: "slider.horizontal.3", title: CWL("完整设置"),
                                 detail: CWL("输出、声音、CarPlay 外观与诊断"), trailing: nil)
                    }
                    .buttonStyle(.plain)
                    Divider()
                    YadeaRow(icon: "number", title: CWL("版本"),
                             detail: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0",
                             trailing: nil)
                }
                Text(CWL("本应用基于 CarWithin（AGPL-3.0）修改，与 Apple、雅迪官方无隶属关系，仅供个人车辆研究使用。"))
                    .font(.system(size: 11)).foregroundColor(YadeaTheme.inkTertiary)
                    .lineSpacing(3)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(YadeaTheme.background.ignoresSafeArea())
    }
}
