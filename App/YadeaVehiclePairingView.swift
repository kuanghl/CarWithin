import SwiftUI

/// Experimental Yadea vehicle BLE pairing page. It is pushed from the Yadea
/// output settings, mirroring the Ninebot vehicle pairing entry.
struct YadeaVehiclePairingView: View {
    @ObservedObject var connection: YadeaVehicleConnection
    @State private var keyHex = ""
    @State private var initHex = ""
    @State private var customHex = ""
    @State private var error: String?
    @AppStorage("yadeaBLEAutoStart") private var autoStart = false

    var body: some View {
        Form {
            Section {
                LabeledContent(CWL("状态"), value: connection.status)
                if let name = connection.connectedName {
                    LabeledContent(CWL("车辆"), value: name)
                }
                LabeledContent(CWL("认证"), value: connection.authenticated ? CWL("已认证") : CWL("未认证"))
            } header: {
                Text(CWL("蓝牙状态"))
            } footer: {
                Text(CWL("需要从 YadeaHook 抓包导出 14 字节 BLE Key（通常以 4105011055 结尾）。认证序列来自逆向抓包，不同固件可能需要调整。"))
            }

            Section {
                Button {
                    if connection.scanning { connection.stopScan() } else { connection.startScan() }
                } label: {
                    Label(connection.scanning ? CWL("停止扫描") : CWL("扫描附近蓝牙车辆"),
                          systemImage: "antenna.radiowaves.left.and.right")
                }
                ForEach(connection.devices) { device in
                    Button {
                        connection.connect(device)
                    } label: {
                        HStack {
                            Text(device.name)
                            Spacer()
                            Text("\(device.rssi) dBm").foregroundColor(.secondary)
                        }
                    }
                }
            } header: {
                Text(CWL("扫描车辆"))
            } footer: {
                Text(CWL("扫描会显示附近所有带名称的 BLE 设备；选择雅迪车辆后会自动查找 6e400001 服务和 b362/6e400002 写入特征。"))
            }

            if connection.connectedName != nil {
                Section {
                    TextField(CWL("14 字节 BLE Key（28 位 HEX）"), text: $keyHex)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.system(.footnote, design: .monospaced))
                    TextField(CWL("INIT 帧（可选，13 字节 HEX）"), text: $initHex)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.system(.footnote, design: .monospaced))
                    Button {
                        do { try connection.authenticate(keyHex: keyHex, initHex: initHex) }
                        catch { error = error.localizedDescription }
                    } label: {
                        Label(CWL("保存并认证"), systemImage: "key.fill")
                    }
                    Button {
                        do { try connection.useSavedKey() }
                        catch { error = error.localizedDescription }
                    } label: {
                        Label(CWL("使用已保存密钥认证"), systemImage: "key.horizontal.fill")
                    }
                    Button(role: .destructive) {
                        connection.disconnect()
                    } label: {
                        Label(CWL("断开蓝牙"), systemImage: "xmark.circle")
                    }
                } header: {
                    Text(CWL("认证"))
                }

                Section {
                    TextField(CWL("自定义 HEX 帧"), text: $customHex)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.system(.footnote, design: .monospaced))
                    Button {
                        do { try connection.sendCustom(hex: customHex) }
                        catch { error = error.localizedDescription }
                    } label: {
                        Label(CWL("发送自定义帧"), systemImage: "paperplane")
                    }
                } header: {
                    Text(CWL("自定义帧"))
                } footer: {
                    Text(CWL("用于验证抓包得到的 5944 状态/控制帧。认证成功后再发送，避免车辆拒绝会话。"))
                }

                if !connection.notifications.isEmpty {
                    Section {
                        ForEach(connection.notifications, id: \.self) { line in
                            Text(line)
                                .font(.system(.caption2, design: .monospaced))
                                .lineLimit(3)
                        }
                    } header: {
                        Text(CWL("车辆通知"))
                    }
                }
            }

            Section {
                Toggle(CWL("认证成功后自动启动雅迪投屏"), isOn: $autoStart)
            } footer: {
                Text(CWL("仅当当前输出为雅迪 5/6/7 寸且未在投屏时生效。iPhone 仍需先加入仪表 Wi-Fi。"))
            }
        }
        .navigationTitle(CWL("雅迪蓝牙车辆"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { keyHex = connection.savedKeyHex }
        .onChange(of: connection.savedKeyHex) { value in keyHex = value }
        .alert(CWL("蓝牙操作失败"), isPresented: Binding(
            get: { error != nil },
            set: { if !$0 { error = nil } }
        )) {
            Button(CWL("好"), role: .cancel) { error = nil }
        } message: {
            Text(error ?? "")
        }
    }
}
