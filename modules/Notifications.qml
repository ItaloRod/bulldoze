import QtQuick
import Quickshell
import Quickshell.Services.Notifications

QtObject {
    id: root

    readonly property int maxBuffer: 25
    property var buffer: []
    property var timestamps: ({})
    readonly property var tracked: serverInstance.trackedNotifications
    property double now: Date.now()
    property Timer ageTimer: Timer {
        running: root.hasNotifications
        repeat: true
        interval: 30000
        onTriggered: root.now = Date.now()
    }

    readonly property var list: buffer
    readonly property int count: buffer ? buffer.length : 0
    readonly property bool hasNotifications: count > 0
    readonly property var current: hasNotifications ? buffer[0] : null
    readonly property var latest: current

    signal notificationReceived(var notification)

    property NotificationServer server: NotificationServer {
        id: serverInstance
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        actionsSupported: true

        onNotification: notif => {
            if (!notif) return
            root.push(notif)
        }
    }

    Component.onCompleted: {
        syncFromTracked()
    }

    function syncFromTracked() {
        if (!tracked) return
        let vals = tracked.values
        if (vals && vals.length !== undefined && vals.length > 0) {
            let cur = []
            for (let i = vals.length - 1; i >= 0 && cur.length < maxBuffer; i--) {
                if (vals[i]) {
                    cur.push(vals[i])
                    if (vals[i].id !== undefined && !root.timestamps[vals[i].id]) {
                        root.timestamps[vals[i].id] = Date.now()
                    }
                    try {
                        vals[i].closed.connect(() => root.remove(vals[i]))
                    } catch(e) {}
                }
            }
            root.buffer = cur
        }
    }

    function push(notif) {
        if (!notif) return

        notif.tracked = true

        let cur = root.buffer ? root.buffer.slice() : []

        // If duplicate id exists, remove old one
        let existingIdx = -1
        for (let i = 0; i < cur.length; i++) {
            if (cur[i] && cur[i].id === notif.id) {
                existingIdx = i
                break
            }
        }
        if (existingIdx !== -1) {
            cur.splice(existingIdx, 1)
        }

        // Push to top of stack (index 0)
        cur.unshift(notif)
        if (notif.id !== undefined) {
            root.timestamps[notif.id] = Date.now()
        }

        // Enforce maximum capacity of 25 (FILO: drop oldest at the bottom)
        while (cur.length > root.maxBuffer) {
            let oldest = cur.pop()
            if (oldest) {
                if (oldest.id !== undefined) delete root.timestamps[oldest.id]
                try { oldest.dismiss() } catch(e) {}
            }
        }

        root.buffer = cur

        try {
            notif.closed.connect(() => {
                root.remove(notif)
            })
        } catch(e) {}

        root.notificationReceived(notif)
    }

    function pop() {
        if (!root.buffer || root.buffer.length === 0) return null
        let cur = root.buffer.slice()
        let topNotif = cur.shift() // Remove top of stack
        if (topNotif) {
            if (topNotif.id !== undefined) delete root.timestamps[topNotif.id]
            try { topNotif.dismiss() } catch(e) {}
        }
        root.buffer = cur
        return topNotif
    }

    function remove(notif) {
        if (!notif || !root.buffer) return
        if (notif.id !== undefined) delete root.timestamps[notif.id]
        let cur = root.buffer.slice()
        let idx = -1
        for (let i = 0; i < cur.length; i++) {
            if (cur[i] === notif || (cur[i] && notif && cur[i].id === notif.id)) {
                idx = i
                break
            }
        }
        if (idx !== -1) {
            cur.splice(idx, 1)
            root.buffer = cur
        }
    }

    function dismiss(notif) {
        if (!notif) return
        try {
            notif.dismiss()
        } catch(e) {}
        remove(notif)
    }

    function dismissAll() {
        if (!root.buffer) return
        let cur = root.buffer.slice()
        for (let i = 0; i < cur.length; i++) {
            if (cur[i]) {
                try {
                    cur[i].dismiss()
                } catch(e) {}
            }
        }
        root.timestamps = ({})
        root.buffer = []
    }

    function getRelativeTime(notif) {
        if (!notif || notif.id === undefined) return ""
        let ts = root.timestamps[notif.id]
        if (!ts) return ""
        let diffSec = Math.max(0, Math.floor((root.now - ts) / 1000))
        if (diffSec < 30) return "agora"
        if (diffSec < 60) return "há 1 min"
        if (diffSec < 3600) return "há " + Math.floor(diffSec / 60) + " min"
        if (diffSec < 86400) {
            let h = Math.floor(diffSec / 3600)
            return h === 1 ? "há 1 hora" : ("há " + h + " horas")
        }
        let d = Math.floor(diffSec / 86400)
        return d === 1 ? "há 1 dia" : ("há " + d + " dias")
    }

    function resolveIconSource(notif) {
        if (!notif) return ""
        let icon = notif.appIcon || notif.image || notif.desktopEntry || ""
        if (icon.startsWith("image://icon/")) icon = icon.slice("image://icon/".length)
        if (icon) {
            if (icon.startsWith("/") || icon.startsWith("file://") || icon.startsWith("image://")) {
                return icon.startsWith("/") ? ("file://" + icon) : icon
            }
            let p = Quickshell.iconPath(icon, true)
            if (p !== "") return p
        }
        if (notif.appName) {
            let p = Quickshell.iconPath(notif.appName.toLowerCase(), true)
            if (p !== "") return p
        }
        return ""
    }
}
