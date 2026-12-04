import Foundation

/// BLE-side adapter for the unified capture log. Calls are made from the
/// CBCentralManager/CBPeripheralDelegate callbacks in YadeaVehicleBLEClient.
enum BLEHooks {
    static func record(_ event: String, fields: [(String, String)], peer: String) {
        guard CaptureLogger.shared.isEnabled else { return }
        var meta: [String: String] = [:]
        for (key, value) in fields { meta[key] = value }
        let hex = meta.removeValue(forKey: "hex")
        let redacted = hex == "REDACTED"
        let direction: String
        if event.hasPrefix("TX") { direction = "tx" }
        else if event.hasPrefix("RX") || event == "ADV" { direction = "rx" }
        else { direction = "event" }
        CaptureLogger.shared.append(CaptureRecord(
            transport: "ble", direction: direction, channel: event, peer: peer,
            hex: redacted ? nil : hex, redacted: redacted,
            note: meta.removeValue(forKey: "note"), meta: meta
        ))
    }
}
