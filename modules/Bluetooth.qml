import QtQuick
import Quickshell.Bluetooth as BlueZ
import Quickshell.Io

QtObject {
    id: root

    readonly property var controller: BlueZ.Bluetooth
    readonly property BlueZ.BluetoothAdapter adapter: controller.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool enabled: Boolean(adapter && adapter.enabled)
    property var connectedDevices: []
    property var pairedDevices: []
    property var discoveredDevices: []
    property var knownDevices: ({})
    property bool initialScanDone: false
    property bool isScanning: false
    property bool isConnecting: false
    property string lastError: ""

    readonly property bool hasConnectedDevices: connectedDevices.length > 0
    readonly property string label: !available ? "Bluetooth indisponível" : (!enabled ? "Bluetooth desligado" : (hasConnectedDevices ? connectedDevices.join(", ") : "Sem dispositivos"))

    function getDeviceIcon(name) {
        if (!name) return ""
        const n = name.toLowerCase()
        if (n.includes("controller") || n.includes("xbox") || n.includes("dualshock") || n.includes("gamepad") || n.includes("dualsense") || n.includes("switch")) {
            return ""
        }
        if (n.includes("headphone") || n.includes("headset") || n.includes("earphone") || n.includes("buds") || n.includes("airpods") || n.includes("earbuds") || n.includes("fone")) {
            return ""
        }
        if (n.includes("sound") || n.includes("speaker") || n.includes("jbl") || n.includes("caixa") || n.includes("audio") || n.includes("boombox")) {
            return ""
        }
        if (n.includes("mouse")) return ""
        if (n.includes("keyboard") || n.includes("teclado")) return ""
        if (n.includes("phone") || n.includes("iphone") || n.includes("galaxy") || n.includes("android")) return ""
        return ""
    }

    property string actionTarget: ""
    property string actionType: ""
    property string scanError: ""

    function dismissNotice() {
        if (isConnecting) return
        actionTarget = ""
        actionType = ""
        lastError = ""
    }

    function toggle() {
        if (adapter && !isConnecting) adapter.enabled = !adapter.enabled
    }

    onEnabledChanged: refresh()

    function runAction(kind, mac) {
        if (!enabled || !mac || !/^([0-9A-F]{2}:){5}[0-9A-F]{2}$/i.test(mac) || isConnecting) return
        actionTarget = mac
        actionType = kind
        lastError = ""
        isConnecting = true
        if (kind === "pair") {
            actionProc.exec(["sh", "-c", 'bluetoothctl pairable on && bluetoothctl pair "$1" && bluetoothctl trust "$1" && bluetoothctl connect "$1"', "_", mac])
        } else {
            actionProc.exec(["bluetoothctl", kind, mac])
        }
    }

    function connectDevice(mac) { runAction("connect", mac) }
    function disconnectDevice(mac) { runAction("disconnect", mac) }
    function pairDevice(mac) { runAction("pair", mac) }
    function removeDevice(mac) { runAction("remove", mac) }

    function startScan() {
        if (!enabled || isScanning || isConnecting) return
        scanError = ""
        root.isScanning = true
        root.discoveredDevices = []
        scanProc.buffer = ""
        scanProc.running = true
    }

    function stopScan() {
        if (scanProc.running) {
            scanProc.running = false
        }
        root.isScanning = false
    }

    function sendConnectNotification(deviceName) {
        notifProc.exec(["notify-send", "-a", "Bluetooth", "-i", "bluetooth", "Bluetooth", "Dispositivo [" + deviceName + "] foi conectado"])
    }

    function refresh() {
        if (enabled && !btProc.running) {
            btProc.buffer = ""
            btProc.running = true
        } else if (!enabled) {
            dismissNotice()
            scanError = ""
            discoveredDevices = []
            connectedDevices = []
            pairedDevices = []
            knownDevices = {}
            root.stopScan()
        }
    }

    property var notifProc: Process {
    }

    property var timer: Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    // Refresh paired and connected devices
    property var proc: Process {
        id: btProc
        command: ["sh", "-c", "bluetoothctl devices Paired; echo '---CONNECTED---'; bluetoothctl devices Connected"]
        
        property string buffer: ""

        stdout: SplitParser {
            onRead: data => {
                btProc.buffer += data + "\n"
            }
        }

        onExited: (code, status) => {
            if (code !== 0 || !root.enabled) return
            
            const raw = btProc.buffer.replace(/\u001b\[[0-9;]*[a-zA-Z]/g, "").trim()
            btProc.buffer = ""
            if (!raw) {
                root.connectedDevices = []
                root.pairedDevices = []
                return
            }
            
            const sections = raw.split("---CONNECTED---")
            const pairedRaw = (sections[0] || "").trim().split("\n")
            const connRaw = (sections[1] || "").trim().split("\n")

            const connMacs = new Set()
            const currentMap = {}
            const currentNames = []

            for (let line of connRaw) {
                const l = line.trim()
                if (l.startsWith("Device ")) {
                    const parts = l.split(" ")
                    if (parts.length >= 2) {
                        const mac = parts[1]
                        connMacs.add(mac)
                    }
                }
            }

            const pList = []
            for (let line of pairedRaw) {
                const l = line.trim()
                if (l.startsWith("Device ")) {
                    const parts = l.split(" ")
                    if (parts.length >= 3) {
                        const mac = parts[1]
                        const name = parts.slice(2).join(" ").trim()
                        const isConn = connMacs.has(mac)
                        pList.push({
                            mac: mac,
                            name: name,
                            connected: isConn,
                            icon: root.getDeviceIcon(name)
                        })
                        if (isConn) {
                            currentMap[mac] = name
                            if (!currentNames.includes(name)) {
                                currentNames.push(name)
                            }
                        }
                    }
                }
            }

            // Notification check
            if (root.initialScanDone) {
                for (const mac in currentMap) {
                    if (!root.knownDevices[mac]) {
                        root.sendConnectNotification(currentMap[mac])
                    }
                }
            } else {
                root.initialScanDone = true
            }

            root.knownDevices = currentMap
            root.connectedDevices = currentNames
            if (JSON.stringify(root.pairedDevices) !== JSON.stringify(pList)) root.pairedDevices = pList
        }
    }

    // Device Action Process
    property var actionProc: Process {
        onExited: code => {
            root.isConnecting = false
            if (code !== 0) {
                root.lastError = root.actionType === "pair" ? "Não foi possível parear o dispositivo."
                    : root.actionType === "remove" ? "Não foi possível remover o dispositivo."
                    : root.actionType === "disconnect" ? "Não foi possível desconectar o dispositivo."
                    : "Não foi possível conectar ao dispositivo."
            } else {
                root.dismissNotice()
            }
            root.refresh()
        }
    }

    // Active Discovery Scanner Process
    property var scanProcess: Process {
        id: scanProc
        command: ["bluetoothctl", "--timeout", "15", "scan", "on"]
        property string buffer: ""

        stdout: SplitParser {
            onRead: data => {
                const clean = (data || "").toString().replace(/\u001b\[[0-9;]*[a-zA-Z]/g, "")
                const lines = clean.split("\n")
                const currentDiscovered = Object.assign([], root.discoveredDevices)
                const existingMacs = new Set(root.pairedDevices.map(d => d.mac))
                
                for (let line of lines) {
                    const l = line.trim()
                    if (!l) continue
                    if (l.includes("[NEW] Device ") || l.includes("[CHG] Device ") || l.startsWith("Device ")) {
                        const match = l.match(/(?:\[(?:NEW|CHG)\]\s+)?Device\s+([0-9A-Fa-f:]{17})\s*(.*)/)
                        if (match) {
                            const mac = match[1]
                            let name = (match[2] || "").replace(/\[.*?\]/g, "").trim()
                            if (name.startsWith("Name: ")) name = name.replace("Name: ", "").trim()
                            if (name.startsWith("Alias: ")) name = name.replace("Alias: ", "").trim()
                            
                            const ignorePrefixes = [
                                "RSSI:", "TxPower:", "ManufacturerData", "ServicesResolved:",
                                "Connected:", "Paired:", "LegacyPairing:", "Modalias:",
                                "UUIDs:", "Class:", "Icon:", "Blocked:", "Trusted:",
                                "Adapter:", "WakeAllowed:", "Bonded:"
                            ]
                            const isIgnored = ignorePrefixes.some(p => name.startsWith(p))
                            
                            if (name && !isIgnored && !existingMacs.has(mac)) {
                                const idx = currentDiscovered.findIndex(d => d.mac === mac)
                                const devObj = {
                                    mac: mac,
                                    name: name,
                                    icon: root.getDeviceIcon(name)
                                }
                                if (idx >= 0) {
                                    currentDiscovered[idx] = devObj
                                } else {
                                    currentDiscovered.push(devObj)
                                }
                            }
                        }
                    }
                }
                if (JSON.stringify(root.discoveredDevices) !== JSON.stringify(currentDiscovered)) root.discoveredDevices = currentDiscovered
            }
        }

        onExited: (code, status) => {
            if (code !== 0 && root.isScanning && root.enabled) root.scanError = "Não foi possível buscar dispositivos."
            root.isScanning = false
        }
    }
}
