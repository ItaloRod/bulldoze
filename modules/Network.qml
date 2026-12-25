import QtQuick
import Quickshell.Networking
import Quickshell.Io

QtObject {
    id: root

    readonly property bool enabled: Networking.wifiEnabled
    readonly property var deviceModel: Networking.devices
    readonly property bool hardwareEnabled: Networking.wifiHardwareEnabled
        && deviceModel.values.some(device => device.type === DeviceType.Wifi)
    readonly property bool available: hardwareEnabled && enabled
    property string ssid: ""
    property int currentSignal: 0
    property string currentSecurity: ""
    property string currentIp: ""
    property string activeDevice: ""
    property var availableNetworks: []
    property bool isScanning: false
    property bool isConnecting: false
    property string lastError: ""

    property string actionTarget: ""
    property string actionType: ""
    property string scanError: ""
    readonly property string label: !hardwareEnabled ? "Wi-Fi indisponível" : !enabled ? "Wi-Fi desligado"
        : isConnecting ? "Aguarde…" : ssid || "Desconectado"

    function dismissNotice() {
        if (isConnecting) return
        lastError = ""
        actionType = ""
        actionTarget = ""
    }

    onAvailableChanged: {
        if (!available) {
            availableNetworks = []
            dismissNotice()
            scanError = ""
            ssid = ""
            activeDevice = ""
            currentIp = ""
            currentSignal = 0
            currentSecurity = ""
        } else {
            refresh()
            scanNetworks(true)
        }
    }

    function toggle() {
        if (hardwareEnabled && !isConnecting) Networking.wifiEnabled = !enabled
    }

    function refresh() {
        if (available && !wifiActiveProc.running) wifiActiveProc.running = true
    }

    function scanNetworks(force) {
        if (!available || isScanning || isConnecting) return
        scanError = ""
        isScanning = true
        scanProc.buffer = ""
        scanProc.exec(["nmcli", "-t", "-e", "yes", "-f", "IN-USE,BSSID,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", force ? "yes" : "no"])
    }

    function runAction(kind, target, args, password) {
        if (!available || !target || isConnecting || isScanning) return
        actionTarget = target
        actionType = kind
        lastError = ""
        isConnecting = true
        actionProc.pendingPassword = password || ""
        actionProc.stdinEnabled = !!password
        actionProc.exec(args)
    }

    function connectToNetwork(targetSsid, password) {
        const args = ["nmcli", "--wait", "30"]
        if (password) args.push("--ask")
        args.push("dev", "wifi", "connect", targetSsid)
        runAction("connect", targetSsid, args, password)
    }

    function disconnectCurrent() {
        if (activeDevice) runAction("disconnect", ssid, ["nmcli", "device", "disconnect", activeDevice])
    }

    function parseNmcliFields(line) {
        const fields = []
        let field = ""
        let escaped = false
        for (let i = 0; i < line.length; i++) {
            const ch = line[i]
            if (escaped) { field += ch; escaped = false }
            else if (ch === "\\") escaped = true
            else if (ch === ":") { fields.push(field); field = "" }
            else field += ch
        }
        if (escaped) field += "\\"
        fields.push(field)
        return fields
    }

    function forgetNetwork(targetSsid) {
        runAction("remove", targetSsid, ["nmcli", "con", "delete", "id", targetSsid])
    }

    property var timer: Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.refresh()
        }
    }

    // O nome do perfil pode diferir do SSID. Leia a rede em uso uma vez
    // por ciclo, mesmo que o nmcli devolva outras redes em linhas seguintes.
    property var activeProc: Process {
        id: wifiActiveProc
        command: ["nmcli", "-t", "-e", "yes", "-f", "IN-USE,SSID,DEVICE", "device", "wifi", "list", "--rescan", "no"]
        property string current: ""
        property string device: ""
        stdout: SplitParser {
            onRead: data => {
                const fields = root.parseNmcliFields(data)
                if (fields[0] === "*" && fields.length >= 3) {
                    wifiActiveProc.current = fields[1]
                    wifiActiveProc.device = fields[2]
                }
            }
        }
        onExited: code => {
            root.ssid = code === 0 && root.available ? current : ""
            root.activeDevice = root.ssid ? device : ""
            current = ""
            device = ""
            if (root.activeDevice && !ipProc.running) {
                ipProc.device = root.activeDevice
                ipProc.buffer = ""
                ipProc.exec(["ip", "-4", "-o", "addr", "show", "dev", root.activeDevice])
            } else if (!root.activeDevice) {
                root.currentIp = ""
                root.currentSignal = 0
                root.currentSecurity = ""
            }
        }
    }

    // IP address fetcher
    property var ipProcess: Process {
        id: ipProc
        property string device: ""
        property string buffer: ""
        stdout: SplitParser {
            onRead: data => {
                ipProc.buffer += data + "\n"
            }
        }
        onExited: (code, status) => {
            if (root.activeDevice !== device) return
            let address = ""
            if (code === 0) {
                const lines = ipProc.buffer.split("\n")
                ipProc.buffer = ""
                for (let line of lines) {
                    const l = line.trim()
                    const parts = l.split(/\s+/)
                    const inetIndex = parts.indexOf("inet")
                    if (inetIndex >= 0 && parts[inetIndex + 1] && !parts[inetIndex + 1].startsWith("127.")) {
                        address = parts[inetIndex + 1].split("/")[0]
                        break
                    }
                }
            }
            root.currentIp = address
        }
    }

    // Network Scanner Process
    property var scanProcess: Process {
        id: scanProc
        property string buffer: ""
        stdout: SplitParser {
            onRead: data => {
                scanProc.buffer += data + "\n"
            }
        }
        onExited: (code, status) => {
            root.isScanning = false
            if (!root.available) return
            if (code !== 0) {
                root.scanError = "Não foi possível buscar redes."
                return
            }
            const lines = scanProc.buffer.split("\n")
            scanProc.buffer = ""
            const netMap = Object.create(null)

            for (let line of lines) {
                if (!line.trim()) continue
                const parts = root.parseNmcliFields(line)
                if (parts.length >= 5) {
                    const inUse = parts[0].trim() === "*"
                    const bssid = parts[1].trim()
                    const ssidName = parts[2]
                    const signal = parseInt(parts[3]) || 0
                    const security = parts.slice(4).join(":").trim()

                    if (!ssidName) continue // skip unnamed/hidden SSID

                    if (!netMap[ssidName] || inUse || (!netMap[ssidName].inUse && signal > netMap[ssidName].signal)) {
                        netMap[ssidName] = {
                            inUse: inUse,
                            bssid: bssid,
                            ssid: ssidName,
                            signal: signal,
                            security: security
                        }
                    }
                    if (inUse) {
                        root.currentSignal = signal
                        root.currentSecurity = security
                    }
                }
            }

            const list = Object.values(netMap)
            list.sort((a, b) => {
                if (a.inUse && !b.inUse) return -1
                if (!a.inUse && b.inUse) return 1
                return b.signal - a.signal
            })
            root.availableNetworks = list
        }
    }

    property var actionProc: Process {
        property string pendingPassword: ""
        onStarted: {
            if (pendingPassword) write(pendingPassword + "\n")
            pendingPassword = ""
            stdinEnabled = false
        }
        onExited: code => {
            pendingPassword = ""
            root.isConnecting = false
            if (code !== 0) {
                root.lastError = root.actionType === "connect" ? "Não foi possível conectar à rede."
                    : root.actionType === "disconnect" ? "Não foi possível desconectar da rede."
                    : "Não foi possível esquecer a rede."
            } else {
                root.dismissNotice()
                root.scanNetworks(false)
            }
            root.refresh()
        }
    }
}
