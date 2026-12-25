import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    property string configPath: Quickshell.env("HOME") + "/.config/bulldoze/privacy.json"

    property string displayName: "Usuário"
    property string loginUser: "usuario"
    property string hostName: "bulldoze"
    property string avatarPath: ""
    property bool hasAvatar: false
    property string initial: "U"
    property string avatarUrl: ""

    // Privacy / Streamer Mode for screenshots (blurs display name and hostname)
    property bool privacyMode: false
    property real privacyBlur: privacyMode ? 1.0 : 0.0

    Behavior on privacyBlur {
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }

    function togglePrivacy() {
        privacyMode = !privacyMode
        savePrivacy()
    }

    function loadPrivacy() {
        if (!privacyReadProc.running) {
            privacyReadProc.running = true
        }
    }

    function savePrivacy() {
        privacyWriteProc.pendingPayload = JSON.stringify({privacy: privacyMode}) + "\n"
        privacyWriteProc.exec(["python3", decodeURIComponent(Qt.resolvedUrl("../scripts/write-config.py").toString().replace("file://", "")), configPath])
    }

    property var privacyReadProc: Process {
        id: privacyReadProc
        command: ["sh", "-c", "cat \"$1\" 2>/dev/null | tr '\\n' ' '", "_", root.configPath]
        stdout: SplitParser {
            onRead: data => {
                try {
                    const parsed = JSON.parse(data.trim())
                    root.privacyMode = !!parsed.privacy
                } catch (e) {}
            }
        }
    }

    property var privacyWriteProc: Process {
        id: privacyWriteProc
        stdinEnabled: true
        property string pendingPayload: ""
        onStarted: {
            write(pendingPayload)
            pendingPayload = ""
        }
    }

    function refresh() {
        if (!syncProc.running) {
            syncProc.running = true
        }
        loadPrivacy()
    }

    property var timer: Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    property var proc: Process {
        id: syncProc
        command: ["python3", decodeURIComponent(Qt.resolvedUrl("../scripts/sync-profile.py").toString().replace("file://", ""))]
        stdout: SplitParser {
            onRead: data => {
                try {
                    const parsed = JSON.parse(data.trim())
                    if (parsed.displayName) root.displayName = parsed.displayName
                    if (parsed.loginUser) root.loginUser = parsed.loginUser
                    if (parsed.hostName) root.hostName = parsed.hostName
                    root.avatarPath = parsed.avatarPath || ""
                    root.hasAvatar = parsed.hasAvatar || false
                    root.initial = parsed.initial || (root.displayName ? root.displayName[0].toUpperCase() : "U")
                    root.avatarUrl = parsed.avatarUrl || ""
                } catch (e) {
                    // Ignore parse errors on partial stream
                }
            }
        }
    }

    Component.onCompleted: loadPrivacy()
}
