import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    property string configPath: Quickshell.env("HOME") + "/.config/bulldoze/appearance.json"
    property string topBarIconColor: "white" // "white" | "black"
    readonly property color topBarColor: (topBarIconColor === "black") ? "#000000" : "#FFFFFF"

    property bool reduceMotion: false
    property bool openOnHover: true
    property var savedSettings: ({})
    function setMotionReduced(reduced) {
        reduceMotion = reduced
        saveConfig()
    }

    function setHoverEnabled(enabled) {
        openOnHover = enabled
        saveConfig()
    }

    function setTopBarIconColor(colorName) {
        if (colorName === "black" || colorName === "white") {
            topBarIconColor = colorName
            saveConfig()
        }
    }

    function toggleTopBarIconColor() {
        topBarIconColor = (topBarIconColor === "black") ? "white" : "black"
        saveConfig()
    }

    function loadConfig() {
        if (!readProc.running) {
            readProc.running = true
        }
    }

    function saveConfig() {
        const payload = JSON.stringify(Object.assign({}, savedSettings, {
            topBarIconColor, reduceMotion, openOnHover
        }))
        writeProc.pendingPayload = payload + "\n"
        if (writeProc.running) return
        writeProc.exec(["python3", decodeURIComponent(Qt.resolvedUrl("../scripts/write-config.py").toString().replace("file://", "")), configPath])
    }

    property var configReader: Process {
        id: readProc
        command: ["sh", "-c", "cat \"$1\" 2>/dev/null || echo '{\"topBarIconColor\":\"white\"}'", "_", root.configPath]
        property string buffer: ""
        stdout: SplitParser { onRead: data => readProc.buffer += data + "\n" }
        onExited: {
            try {
                const parsed = JSON.parse(buffer)
                if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return
                root.savedSettings = parsed
                if (["black", "white"].includes(parsed.topBarIconColor))
                    root.topBarIconColor = parsed.topBarIconColor
                if (typeof parsed.reduceMotion === "boolean") root.reduceMotion = parsed.reduceMotion
                if (typeof parsed.openOnHover === "boolean") root.openOnHover = parsed.openOnHover
            } catch (error) {
                console.warn("Falha ao ler aparência", error)
            } finally {
                buffer = ""
            }
        }
    }

    property var configWriter: Process {
        id: writeProc
        stdinEnabled: true
        property string pendingPayload: ""
        onExited: (code, status) => {
            if (code !== 0) console.warn("Falha ao salvar aparência")
            if (pendingPayload) Qt.callLater(root.saveConfig)
        }
        onStarted: {
            write(pendingPayload)
            pendingPayload = ""
        }
    }

    Component.onCompleted: loadConfig()
}
