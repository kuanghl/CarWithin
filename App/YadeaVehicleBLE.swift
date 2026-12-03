import Foundation
import Combine
import CoreBluetooth
import Security

/// Experimental Yadea vehicle BLE link.
///
/// The Yadea app talks to the vehicle over a Nordic-UART-style service
/// (`6e400001-...`) and a custom authentication characteristic
/// (`0000b362-d6d8-c7ec-bdf0-eab1bfc6bcbc`). The server-issued 14-byte BLE
/// key is the KEY frame captured by YadeaHook. We replay the documented
/// INIT/KEY/QUERY/VERSION/QUERY2 sequence and surface every notification;
/// status/control frames can be sent manually while the protocol is verified.
final class YadeaVehicleConnection: NSObject, ObservableObject {
    struct Device: Identifiable, Equatable {
        let id: UUID
        let name: String
        let rssi: Int
    }

    static let serviceUUID = CBUUID(string: "6e400001-b5a3-f393-e0a9-e50e24dcca9e")
    static let notifyUUID = CBUUID(string: "6e400003-b5a3-f393-e0a9-e50e24dcca9e")
    static let nusWriteUUID = CBUUID(string: "6e400002-b5a3-f393-e0a9-e50e24dcca9e")
    static let authWriteUUID = CBUUID(string: "0000b362-d6d8-c7ec-bdf0-eab1bfc6bcbc")

    @Published private(set) var devices: [Device] = []
    @Published private(set) var scanning = false
    @Published private(set) var status = CWL("尚未扫描")
    @Published private(set) var connectedName: String?
    @Published private(set) var authenticated = false
    @Published private(set) var notifications: [String] = []
    @Published private(set) var savedKeyHex = ""
    @Published private(set) var captureCount = 0

    var onLog: ((String) -> Void)?
    var onAuthenticated: (() -> Void)?

    private var central: CBCentralManager!
    private var known: [UUID: CBPeripheral] = [:]
    private var target: CBPeripheral?
    private var writeCharacteristic: CBCharacteristic?
    private var notifyCharacteristic: CBCharacteristic?
    private var authFrames: [Data] = []
    private var authIndex = 0
    private var authInFlight = false
    private var wroteAuth = false
    private var captureLines: [String] = []

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main,
                                   options: [CBCentralManagerOptionShowPowerAlertKey: true])
    }

    deinit {
        central?.stopScan()
        if let target { central?.cancelPeripheralConnection(target) }
    }

    func startScan() {
        guard central.state == .poweredOn else {
            status = CWL("请先开启 iPhone 蓝牙")
            return
        }
        devices = []; known = [:]
        scanning = true
        status = CWL("正在扫描附近的蓝牙车辆…")
        capture("SCAN_START")
        central.scanForPeripherals(withServices: nil,
                                   options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
    }

    func stopScan() {
        central?.stopScan()
        scanning = false
        if target == nil { status = CWL("扫描已停止") }
    }

    func connect(_ device: Device) {
        guard let peripheral = known[device.id] else { return }
        central.stopScan(); scanning = false
        target = peripheral
        peripheral.delegate = self
        connectedName = device.name
        authenticated = false
        notifications = []
        status = CWL("正在连接 {1}…", [device.name])
        capture("CONNECT", [("id", device.id.uuidString), ("name", device.name)])
        central.connect(peripheral, options: nil)
    }

    func disconnect() {
        if let target { central?.cancelPeripheralConnection(target) }
        target = nil
        writeCharacteristic = nil
        notifyCharacteristic = nil
        connectedName = nil
        authenticated = false
        status = CWL("蓝牙已断开")
    }

    /// `keyHex` is the 14-byte KEY frame captured from YadeaHook
    /// (`BleAuthStore.keyHex`, 28 hex characters, usually ends with `4105011055`).
    func authenticate(keyHex: String, initHex: String? = nil) throws {
        guard let peripheral = target, let write = writeCharacteristic else {
            throw YadeaBLEError.notReady
        }
        let key = try YadeaBLEKeyStore.parse(keyHex)
        let initial: Data
        if let initHex, !initHex.isEmpty {
            let parsed = try YadeaBLEKeyStore.parseHex(initHex)
            guard parsed.count == 13 else { throw YadeaBLEError.invalidHex }
            initial = parsed
        } else {
            initial = YadeaVehicleConnection.initFrame()
        }
        if let id = target?.identifier { YadeaBLEKeyStore.save(key, for: id) }
        savedKeyHex = key.map { String(format: "%02X", $0) }.joined()
        capture("AUTH_START", [("keyLen", String(key.count)), ("init", initial.map { String(format: "%02X", $0) }.joined())])

        wroteAuth = true
        authenticated = false
        authFrames = [
            initial,
            key,
            Data([0x5a, 0x96, 0x00]),
            Data("1.4.0".utf8),
            Data([0x02, 0x5e, 0x04, 0x40, 0x00, 0x00, 0x03])
        ]
        authIndex = 0
        status = CWL("正在发送 BLE 认证序列…")
        onLog?(CWL("雅迪 BLE：开始认证（{1} 帧）", [String(authFrames.count)]))
        writeNextAuthFrame(peripheral: peripheral, characteristic: write)
    }

    func useSavedKey() throws {
        guard let id = target?.identifier, let key = YadeaBLEKeyStore.load(for: id) else {
            throw YadeaBLEError.noSavedKey
        }
        try authenticate(keyHex: key.map { String(format: "%02X", $0) }.joined())
    }

    func sendCustom(hex: String) throws {
        guard let peripheral = target, let write = writeCharacteristic else {
            throw YadeaBLEError.notReady
        }
        let data = try YadeaBLEKeyStore.parseHex(hex)
        guard !data.isEmpty else { throw YadeaBLEError.invalidHex }
        peripheral.writeValue(data, for: write, type: writeType(write))
        onLog?(CWL("雅迪 BLE 发送：{1}", [hex.uppercased()]))
    }

    private func writeNextAuthFrame(peripheral: CBPeripheral, characteristic: CBCharacteristic) {
        guard authIndex < authFrames.count else {
            status = CWL("认证序列已发送，等待车辆通知…")
            return
        }
        let frame = authFrames[authIndex]
        authIndex += 1
        authInFlight = true
        let type = writeType(characteristic)
        peripheral.writeValue(frame, for: characteristic, type: type)
        let redacted = authIndex == 2 ? "KEY(14B)" : frame.map { String(format: "%02X", $0) }.joined()
        capture("TX", [("uuid", characteristic.uuid.uuidString), ("len", String(frame.count)), ("data", redacted)])
        onLog?(CWL("雅迪 BLE 认证帧 {1}/{2}：{3}", [
            String(authIndex), String(authFrames.count),
            frame.map { String(format: "%02X", $0) }.joined()
        ]))
        if type == .withoutResponse {
            authInFlight = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self, weak peripheral] in
                guard let self, let peripheral else { return }
                self.writeNextAuthFrame(peripheral: peripheral, characteristic: characteristic)
            }
        }
    }

    private func writeType(_ characteristic: CBCharacteristic) -> CBCharacteristicWriteType {
        characteristic.properties.contains(.write) ? .withResponse : .withoutResponse
    }

    private static func initFrame() -> Data {
        var random = [UInt8](repeating: 0, count: 3)
        _ = SecRandomCopyBytes(kSecRandomDefault, random.count, &random)
        return Data(random) + Data([0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x01, 0x00, 0x28, 0x01])
    }

    private func appendNotification(_ data: Data) {
        let hex = data.map { String(format: "%02X", $0) }.joined()
        notifications.insert(hex, at: 0)
        if notifications.count > 30 { notifications.removeLast() }
        capture("RX", [("uuid", notifyCharacteristic?.uuid.uuidString ?? ""), ("len", String(data.count)), ("data", hex)])
        onLog?(CWL("雅迪 BLE 通知：{1}", [hex]))
        if wroteAuth && !authenticated {
            authenticated = true
            status = CWL("车辆已响应蓝牙认证")
            onAuthenticated?()
        }
    }

    var captureText: String { captureLines.joined(separator: "\n") }

    func clearCapture() {
        captureLines.removeAll()
        captureCount = 0
    }

    func exportCapture() -> URL? {
        let stamp = ISO8601DateFormatter().string(from: Date())
            .replacingOccurrences(of: ":", with: "-")
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("yadea-ble-capture-\(stamp).txt")
        let header = "# CarWithin Yadea BLE capture\n# This is CarWithin's own CoreBluetooth session, not the Yadea SmartMoto app's traffic.\n"
        do {
            try (header + captureText + "\n").write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            onLog?(CWL("导出雅迪 BLE 抓包失败：{1}", [error.localizedDescription]))
            return nil
        }
    }

    private func capture(_ event: String, _ fields: [(String, String)] = []) {
        let stamp = ISO8601DateFormatter().string(from: Date())
        let body = fields.map { "\($0.0)=\($0.1)" }.joined(separator: "|")
        captureLines.append("YADEA_CAP|\(stamp)|\(event)|\(body)")
        if captureLines.count > 5_000 { captureLines.removeFirst(1_000) }
        captureCount = captureLines.count
    }
}

extension YadeaVehicleConnection: @preconcurrency CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        capture("STATE", [("state", String(describing: central.state.rawValue))])
        switch central.state {
        case .poweredOn:
            if scanning { startScan() }
        case .unauthorized:
            status = CWL("蓝牙权限被拒绝，请在系统设置中允许 CarWithin 使用蓝牙")
        case .poweredOff:
            status = CWL("请开启 iPhone 蓝牙")
        case .unsupported:
            status = CWL("当前设备不支持蓝牙")
        default:
            break
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String)
            ?? peripheral.name
            ?? CWL("未命名设备")
        known[peripheral.identifier] = peripheral
        let item = Device(id: peripheral.identifier, name: name, rssi: RSSI.intValue)
        capture("ADV", [
            ("id", peripheral.identifier.uuidString),
            ("name", name),
            ("rssi", String(RSSI.intValue)),
            ("services", (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID])?.map(\.uuidString).joined(separator: ",") ?? ""),
            ("manufacturer", (advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data)?.map { String(format: "%02X", $0) }.joined() ?? "")
        ])
        if let index = devices.firstIndex(where: { $0.id == item.id }) {
            devices[index] = item
        } else {
            devices.append(item)
        }
        devices.sort { $0.rssi > $1.rssi }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        status = CWL("蓝牙已连接，正在发现服务…")
        connectedName = peripheral.name
        capture("CONNECTED", [("name", peripheral.name ?? "")])
        peripheral.discoverServices([YadeaVehicleConnection.serviceUUID])
        // Some firmware exposes the auth characteristic outside the NUS service.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self, weak peripheral] in
            guard let self, let peripheral else { return }
            if self.writeCharacteristic?.uuid != YadeaVehicleConnection.authWriteUUID {
                peripheral.discoverServices(nil)
            }
        }
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        status = CWL("蓝牙连接失败：{1}", [error?.localizedDescription ?? CWL("未知错误")])
        target = nil
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        if target === peripheral {
            target = nil
            writeCharacteristic = nil
            notifyCharacteristic = nil
            authenticated = false
            status = CWL("雅迪蓝牙已断开")
            capture("DISCONNECTED", [("error", error?.localizedDescription ?? "")])
        }
    }
}

extension YadeaVehicleConnection: @preconcurrency CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error {
            status = CWL("发现服务失败：{1}", [error.localizedDescription]); return
        }
        capture("SERVICES", [("uuids", (peripheral.services ?? []).map(\.uuid.uuidString).joined(separator: ","))])
        for service in peripheral.services ?? [] {
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        if let error {
            status = CWL("发现特征失败：{1}", [error.localizedDescription]); return
        }
        for characteristic in service.characteristics ?? [] {
            capture("CHARACTERISTIC", [
                ("service", service.uuid.uuidString),
                ("uuid", characteristic.uuid.uuidString),
                ("props", String(characteristic.properties.rawValue))
            ])
            if characteristic.uuid == YadeaVehicleConnection.notifyUUID {
                notifyCharacteristic = characteristic
                peripheral.setNotifyValue(true, for: characteristic)
            }
            if characteristic.uuid == YadeaVehicleConnection.authWriteUUID ||
                characteristic.uuid == YadeaVehicleConnection.nusWriteUUID {
                writeCharacteristic = characteristic
                onLog?(CWL("雅迪 BLE 写入特征：{1}", [characteristic.uuid.uuidString]))
            } else if writeCharacteristic == nil,
                      characteristic.properties.contains(.write) || characteristic.properties.contains(.writeWithoutResponse) {
                // Last-resort fallback for firmware with a different write UUID.
                if service.uuid == YadeaVehicleConnection.serviceUUID {
                    writeCharacteristic = characteristic
                    onLog?(CWL("雅迪 BLE 写入特征（回退）：{1}", [characteristic.uuid.uuidString]))
                }
            }
        }
        if let id = target?.identifier {
            savedKeyHex = YadeaBLEKeyStore.load(for: id)?.map { String(format: "%02X", $0) }.joined() ?? ""
        }
        if writeCharacteristic != nil {
            status = notifyCharacteristic == nil
                ? CWL("已找到写入特征，等待通知特征…")
                : CWL("已连接，可导入 14 字节 BLE Key 认证")
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        if let error {
            status = CWL("通知订阅失败：{1}", [error.localizedDescription])
        } else if characteristic.isNotifying {
            status = CWL("已连接，可导入 14 字节 BLE Key 认证")
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        capture("TX_DONE", [("uuid", characteristic.uuid.uuidString), ("error", error?.localizedDescription ?? "")])
        if let error {
            status = CWL("蓝牙写入失败：{1}", [error.localizedDescription])
            authInFlight = false
            return
        }
        guard authInFlight else { return }
        authInFlight = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { [weak self, weak peripheral] in
            guard let self, let peripheral, let write = self.writeCharacteristic else { return }
            self.writeNextAuthFrame(peripheral: peripheral, characteristic: write)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, let data = characteristic.value, !data.isEmpty else { return }
        appendNotification(data)
    }
}

enum YadeaBLEError: LocalizedError {
    case notReady
    case invalidHex
    case noSavedKey

    var errorDescription: String? {
        switch self {
        case .notReady: return CWL("请先连接雅迪车辆的蓝牙服务")
        case .invalidHex: return CWL("蓝牙帧必须是有效的十六进制")
        case .noSavedKey: return CWL("没有保存过该车辆的 BLE Key")
        }
    }
}

enum YadeaBLEKeyStore {
    private static let service = "local.tds.carkit.yadea.ble"

    static func parseHex(_ hex: String) throws -> Data {
        let clean = hex.replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "\n", with: "")
        guard clean.count % 2 == 0,
              clean.range(of: "^[0-9A-Fa-f]+$", options: .regularExpression) != nil else {
            throw YadeaBLEError.invalidHex
        }
        var data = Data(capacity: clean.count / 2)
        var index = clean.startIndex
        while index < clean.endIndex {
            let end = clean.index(index, offsetBy: 2)
            guard let byte = UInt8(clean[index..<end], radix: 16) else { throw YadeaBLEError.invalidHex }
            data.append(byte)
            index = end
        }
        return data
    }

    static func parse(_ hex: String) throws -> Data {
        let data = try parseHex(hex)
        guard data.count == 14 else { throw YadeaBLEError.invalidHex }
        return data
    }

    static func save(_ data: Data, for id: UUID) {
        let query = baseQuery(id)
        SecItemDelete(query as CFDictionary)
        var value = query
        value[kSecValueData as String] = data
        value[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(value as CFDictionary, nil)
    }

    static func load(for id: UUID) -> Data? {
        var query = baseQuery(id)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    private static func baseQuery(_ id: UUID) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: id.uuidString]
    }
}

enum YadeaInstrumentProbe {
    static func check(host: String, completion: @escaping (Result<String, Error>) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let socket = try TailingSocket.create()
                defer { socket.close() }
                try socket.connect(localIP: ReceiverConfiguration.wifiIPv4Address() ?? "0.0.0.0",
                                   remoteIP: host, port: YadeaProtocol.controlPort, timeout: 2)
                DispatchQueue.main.async {
                    completion(.success(CWL("仪表 TCP 8888 可连接：{1}", [host])))
                }
            } catch {
                DispatchQueue.main.async {
                    completion(.failure(error))
                }
            }
        }
    }
}
