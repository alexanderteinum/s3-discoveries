import Cocoa
import CoreBluetooth

final class Remote: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    let service = CBUUID(string: "cbd53170-b161-4b75-9fac-bc832fc197e4")
    let channel = CBUUID(string: "cbd53171-b161-4b75-9fac-bc832fc197e4")
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let status = NSMenuItem()
    let result = NSMenuItem()
    var manager: CBCentralManager!
    var stick: CBPeripheral?
    var link: CBCharacteristic?
    var busy = false

    override init() {
        super.init()
        item.button?.title = "♫ D"
        let menu = NSMenu()
        menu.addItem(status)
        result.title = "Discoveries"
        menu.addItem(result)
        menu.addItem(withTitle: "Save Current Song", action: #selector(saveNow), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Quit Discoveries", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        manager = CBCentralManager(delegate: self, queue: nil)
        Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in self?.player() }
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("com.apple.Music.playerInfo"), object: nil, queue: .main) { [weak self] _ in self?.player() }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        stick = nil
        link = nil
        guard central.state == .poweredOn else {
            status.title = central.state == .unauthorized ? "Allow Bluetooth access" : "Waiting for Bluetooth"
            return
        }
        status.title = "Looking for StickS3…"
        central.scanForPeripherals(withServices: [service])
    }

    func centralManager(_ central: CBCentralManager, didDiscover p: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard stick == nil else { return }
        central.stopScan()
        stick = p
        p.delegate = self
        status.title = "Connecting…"
        central.connect(p)
    }

    func centralManager(_ central: CBCentralManager, didConnect p: CBPeripheral) {
        p.discoverServices([service])
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        centralManagerDidUpdateState(central)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        centralManagerDidUpdateState(central)
    }

    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        guard let s = p.services?.first(where: { $0.uuid == service }) else {
            return manager.cancelPeripheralConnection(p)
        }
        p.discoverCharacteristics([channel], for: s)
    }

    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) {
        guard let c = s.characteristics?.first(where: { $0.uuid == channel }) else {
            return manager.cancelPeripheralConnection(p)
        }
        p.setNotifyValue(true, for: c)
    }

    func peripheral(_ p: CBPeripheral, didUpdateNotificationStateFor c: CBCharacteristic, error: Error?) {
        guard c.isNotifying else { return manager.cancelPeripheralConnection(p) }
        link = c
        lastTrack = Data()
        status.title = "StickS3 connected"
        p.writeValue(Data("R".utf8), for: c, type: .withResponse)
        player()
    }

    func peripheral(_ p: CBPeripheral, didWriteValueFor c: CBCharacteristic, error: Error?) {
        if error != nil { manager.cancelPeripheralConnection(p) }
    }

    func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
        guard error == nil, c === link, let data = c.value else { return }
        switch String(decoding: data, as: UTF8.self) {
        case "A": save(c)
        case "X", "B": player(String(decoding: data, as: UTF8.self))
        default: break
        }
    }

    let playerQueue = DispatchQueue(label: "Discoveries.player")
    var lastTrack = Data()
    var polling = false

    func player(_ command: String = "read") {
        guard let current = link else { return }
        let reading = command == "read"
        if reading && polling { return }
        if reading { polling = true }
        let path = Bundle.main.path(forResource: "Player", ofType: "applescript")!
        playerQueue.async {
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            task.arguments = [path, command]
            let pipe = Pipe()
            task.standardOutput = pipe
            task.standardError = pipe
            var output = ""
            var success = false
            do {
                try task.run()
                output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                task.waitUntilExit()
                success = task.terminationStatus == 0
            } catch { output = error.localizedDescription }
            let response = (success, output)
            DispatchQueue.main.async {
                if reading { self.polling = false }
                guard self.link === current else { return }
                if response.0 {
                    self.sendTrack(response.1, to: current)
                } else {
                    self.result.title = String(response.1.suffix(100))
                    if !reading { self.stick?.writeValue(Data("E".utf8), for: current, type: .withResponse) }
                }
            }
        }
    }

    func sendTrack(_ output: String, to channel: CBCharacteristic) {
        let fields = output.split(separator: "\t", maxSplits: 1, omittingEmptySubsequences: false)
        guard fields.count == 2 else { return }
        func clean(_ field: Substring) -> String {
            var text = field.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            while text.utf8.count > 250 { text.removeLast() }
            return text
        }
        // Use 19 payload bytes per write so the default BLE MTU works too.
        let bytes = Data((clean(fields[0]) + "\t" + clean(fields[1]) + "\n").utf8)
        guard bytes != lastTrack else { return }
        lastTrack = bytes
        for i in stride(from: 0, to: bytes.count, by: 19) {
            var packet = Data((i == 0 ? "+" : ".").utf8)
            packet.append(bytes[i..<min(i + 19, bytes.count)])
            stick?.writeValue(packet, for: channel, type: .withResponse)
        }

    }

    @objc func saveNow() { save(nil) }

    func save(_ request: CBCharacteristic?) {
        guard !busy else {
            if let request { stick?.writeValue(Data("E".utf8), for: request, type: .withResponse) }
            return
        }
        busy = true
        result.title = "Saving…"
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = [Bundle.main.path(forResource: "Save", ofType: "applescript")!]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        process.terminationHandler = { _ in
            let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            DispatchQueue.main.async { self.finish(output, request) }
        }
        do { try process.run() } catch { finish(error.localizedDescription, request) }
    }

    func finish(_ output: String, _ request: CBCharacteristic?) {
        busy = false
        let labels = ["S":"Saved to Discoveries", "D":"Already saved", "N":"Nothing playing"]
        result.title = labels[output] ?? String(output.suffix(100))
        if let request, request === link {
            let code = labels[output] == nil ? "E" : output
            stick?.writeValue(Data(code.utf8), for: request, type: .withResponse)
        }
    }
}

let app = NSApplication.shared
let remote = Remote()
app.run()
