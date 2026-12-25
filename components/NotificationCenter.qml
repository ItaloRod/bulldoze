pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import "."

Item {
    id: root

    property var notifications
    property bool open: false
    property bool reduceMotion: false
    property real topInset: theme.notchHeight + 2 * theme.islandMargin
    readonly property real panelWidth: Math.max(0, Math.min(424, width - 2 * theme.islandMargin))
    readonly property real panelInset: panelWidth < 350 ? theme.spacingSm : theme.spacingLg
    signal closeRequested()

    readonly property alias toastContainer: toastCardContainer
    readonly property alias fullCenterContainer: fullCenterContainer

    Theme {
        id: theme
    }

    Process {
        id: execProc
    }

    Process {
        id: focusLookupProc
        property string pendingTarget: ""
        property string pendingDisplayName: ""
        property var pendingApp: null
        property string buffer: ""
        command: ["hyprctl", "clients", "-j"]
        stdout: SplitParser { onRead: data => focusLookupProc.buffer += data }
        onExited: (code, status) => {
            let windowAddress = ""
            if (code === 0) {
                try {
                    const clients = JSON.parse(buffer)
                    const match = clients.find(client => {
                        const klass = (client.class || "").toLowerCase()
                        const title = (client.title || "").toLowerCase()
                        return (pendingTarget && (klass.includes(pendingTarget) || title.includes(pendingTarget))) ||
                               (pendingDisplayName && title.includes(pendingDisplayName))
                    })
                    if (match) windowAddress = match.address || ""
                } catch (e) {}
            }
            if (windowAddress) {
                execProc.exec(["hyprctl", "dispatch", "focuswindow", "address:" + windowAddress])
            } else if (pendingApp) {
                try { pendingApp.execute() } catch (e) {}
            }
            buffer = ""
            pendingTarget = ""
            pendingDisplayName = ""
            pendingApp = null
        }
    }

    readonly property var notifMod: notifications
    readonly property var notifList: (notifMod && notifMod.list) ? notifMod.list : []
    readonly property int notifCount: (notifMod && notifMod.count !== undefined) ? notifMod.count : 0

    property var toastNotif: null
    readonly property bool toastVisible: !open && toastNotif !== null
    readonly property bool toastPaused: toastHover.hovered || toastCardContainer.activeFocus
    property int remainingMs: 0
    property double deadline: 0
    property int focusedIndex: 0
    property int focusedId: -1
    property bool focusDismiss: false

    function cancelToast() {
        toastTimer.stop()
        toastNotif = null
    }

    function resumeToast() {
        if (toastVisible && !toastPaused) {
            deadline = Date.now() + remainingMs
            toastTimer.interval = remainingMs
            toastTimer.restart()
        }
    }

    onToastPausedChanged: {
        if (toastPaused && toastTimer.running) {
            remainingMs = Math.max(1, deadline - Date.now())
            toastTimer.stop()
        } else if (!toastPaused) {
            resumeToast()
        }
    }

    Connections {
        target: root.notifMod || null
        function onNotificationReceived(notif) {
            if (root.open) return
            toastTimer.stop()
            root.remainingMs = 4500
            root.toastNotif = notif
            root.resumeToast()
        }
    }

    Timer {
        id: toastTimer
        onTriggered: root.cancelToast()
    }

    // The notification service supplies a fresh array on every change. Keep
    // keyboard focus on the same alert, or the closest one after a dismissal.
    function focusCard(index, dismiss) {
        if (!open) return
        if (notifCount === 0) {
            emptyState.forceActiveFocus()
            return
        }
        const card = cards.itemAt(Math.max(0, Math.min(index, notifCount - 1))) as Notice
        if (card) card.selectAction(dismiss)
    }

    function restoreSelection() {
        if (!open || clearButton.activeFocus && notifCount > 0) return
        const index = notifList.findIndex(n => n && n.id === focusedId)
        focusCard(index >= 0 ? index : focusedIndex, focusDismiss)
    }

    onNotifListChanged: {
        if (toastNotif && !notifList.includes(toastNotif)) cancelToast()
        if (open) Qt.callLater(restoreSelection)
    }

    onOpenChanged: {
        cancelToast()
        if (open) {
            focusedIndex = 0
            focusedId = -1
            focusDismiss = false
            scroll.contentY = 0
            Qt.callLater(restoreSelection)
        }
    }

    Keys.onEscapePressed: root.closeRequested()

    MouseArea {
        anchors.fill: parent
        visible: root.open
        onClicked: root.closeRequested()
    }

    // -------------------------------------------------------------------------
    // Deeplink Handler (Actions, Web URLs, Hyprland window focus / App launch)
    // -------------------------------------------------------------------------
    function handleDeeplink(notif) {
        if (!notif) return

        // Native notification actions are the authoritative deep link.
        if (notif.actions && notif.actions.length > 0) {
            let defaultAction = null
            for (let i = 0; i < notif.actions.length; i++) {
                if (notif.actions[i] && notif.actions[i].identifier === "default") {
                    defaultAction = notif.actions[i]
                    break
                }
            }
            if (!defaultAction) {
                defaultAction = notif.actions[0]
            }
            if (defaultAction) {
                try {
                    defaultAction.invoke()
                    root.closeRequested()
                    return
                } catch(e) {
                    console.log("Error invoking notification action:", e)
                }
            }
        }

        // Only open explicit URL hints; notification body text is untrusted content.
        let url = extractUrl(notif)
        if (url) {
            const opened = Qt.openUrlExternally(url)
            if (!opened) execProc.exec(["xdg-open", url])
            root.closeRequested()
            return
        }

        focusOrLaunchApp(notif)
        root.closeRequested()
    }

    function extractUrl(notif) {
        if (!notif) return null
        if (notif.hints) {
            if (typeof notif.hints["url"] === "string" && /^https?:\/\//i.test(notif.hints["url"])) {
                return notif.hints["url"]
            }
            if (typeof notif.hints["x-kde-urls"] === "string" && /^https?:\/\//i.test(notif.hints["x-kde-urls"])) {
                return notif.hints["x-kde-urls"]
            }
            if (Array.isArray(notif.hints["x-kde-urls"]) && notif.hints["x-kde-urls"].length > 0 && /^https?:\/\//i.test(notif.hints["x-kde-urls"][0])) {
                return notif.hints["x-kde-urls"][0]
            }
        }
        return null
    }

    function focusOrLaunchApp(notif) {
        if (!notif) return
        let target = (notif.desktopEntry || notif.appName || "").trim()
        if (!target) return

        let cleanName = target.toLowerCase().replace(".desktop", "")
        if (typeof DesktopEntries !== "undefined" && DesktopEntries && DesktopEntries.applications) {
            let apps = DesktopEntries.applications.values || DesktopEntries.applications
            for (let i = 0; i < apps.length; i++) {
                let app = apps[i]
                if (!app) continue
                let appId = (app.id || "").toLowerCase()
                const appName = (app.name || "").trim().toLowerCase()
                if (appId.replace(/\.desktop$/, "") === cleanName || appName === cleanName) {
                    focusLookupProc.pendingTarget = appId.replace(/\.desktop$/, "")
                    focusLookupProc.pendingDisplayName = appName
                    focusLookupProc.pendingApp = app
                    focusLookupProc.buffer = ""
                    focusLookupProc.running = true
                    break
                }
            }
        }
    }

    component Notice: Item {
        id: card
        required property var notice
        property bool preview: false
        property int position: -1
        readonly property string app: notice && notice.appName ? notice.appName : "Notificação"
        readonly property string summary: notice && notice.summary ? notice.summary : ""
        readonly property string body: notice && notice.body ? notice.body : ""
        readonly property bool narrow: width < 310
        implicitHeight: Math.max(82, texts.implicitHeight + 2 * theme.spacingMd)

        function selectAction(dismiss) {
            const target = dismiss ? dismissButton : activateButton
            target.forceActiveFocus(Qt.TabFocusReason)
            remember(dismiss)
        }

        function remember(dismiss) {
            if (preview || !notice || !root.open) return
            root.focusedIndex = position
            root.focusedId = notice.id
            root.focusDismiss = dismiss
            const y0 = mapToItem(listColumn, 0, 0).y
            scroll.contentY = Math.max(0, Math.min(y0, Math.max(scroll.contentY, y0 + height - scroll.height)))
        }

        function discard() {
            if (!notice || !root.notifMod) return
            const target = notice
            if (preview) root.cancelToast()
            else remember(true)
            root.notifMod.dismiss(target)
        }

        Keys.onDownPressed: if (!preview) root.focusCard(position + 1, dismissButton.activeFocus)
        Keys.onUpPressed: if (!preview) root.focusCard(position - 1, dismissButton.activeFocus)
        Keys.onDeletePressed: discard()

        Rectangle {
            anchors.fill: parent
            color: activateButton.hovered ? theme.hoverFill : card.preview ? "transparent" : theme.itemFill
            radius: theme.radiusCard
            border.width: activateButton.visualFocus ? 2 : 1
            border.color: activateButton.visualFocus ? theme.focusColor : theme.glassBorder
            Behavior on color { enabled: !root.reduceMotion; ColorAnimation { duration: theme.animDurationMicro } }
        }

        Controls.Button {
            id: activateButton
            anchors.fill: parent
            padding: 0
            hoverEnabled: true
            focusPolicy: card.preview ? Qt.NoFocus : Qt.StrongFocus
            Accessible.name: [card.app, card.summary, card.body].filter(Boolean).join(". ")
            Accessible.onPressAction: click()
            Keys.onReturnPressed: click()
            Keys.onEnterPressed: click()
            onActiveFocusChanged: if (activeFocus) card.remember(false)
            onClicked: {
                const target = card.notice
                if (card.preview) root.cancelToast()
                root.handleDeeplink(target)
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            background: null
            contentItem: Item {
                Rectangle {
                    id: iconCircle
                    visible: !card.narrow
                    x: theme.spacingLg
                    y: theme.spacingLg
                    width: 40
                    height: width
                    radius: width / 2
                    color: theme.focusColor
                    IconImage {
                        id: appIcon
                        anchors.centerIn: parent
                        implicitSize: 26
                        source: root.notifMod && card.notice ? root.notifMod.resolveIconSource(card.notice) : ""
                        visible: status === Image.Ready
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: !appIcon.visible
                        text: card.app.charAt(0).toLocaleUpperCase(Qt.locale("pt_BR"))
                        textFormat: Text.PlainText
                        font.weight: Font.DemiBold
                        color: theme.ink
                        font.pixelSize: theme.iconSizeLg
                    }
                }
                Column {
                    id: texts
                    y: theme.spacingMd
                    x: iconCircle.visible ? iconCircle.x + iconCircle.width + theme.spacingMd : theme.spacingMd
                    width: parent.width - x - theme.spacingLg
                    spacing: theme.spacingXs
                    Item {
                        width: parent.width - dismissButton.width
                        height: Math.max(appName.implicitHeight, age.implicitHeight, 24)
                        Text {
                            id: appName
                            width: Math.max(0, parent.width - age.width - theme.spacingSm)
                            anchors.verticalCenter: parent.verticalCenter
                            text: card.app
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.pixelSize: theme.fontSizeLg
                            font.weight: Font.Medium
                            color: theme.textMedium
                        }
                        Text {
                            id: age
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.notifMod && card.notice ? root.notifMod.getRelativeTime(card.notice) : ""
                            color: theme.textMedium
                            font.pixelSize: theme.fontSizeMd
                        }
                    }
                    Text {
                        width: parent.width
                        visible: text.length > 0
                        text: card.summary
                        textFormat: Text.PlainText
                        color: theme.textStrong
                        font.pixelSize: theme.fontSizeXl
                        font.weight: Font.DemiBold
                        wrapMode: Text.Wrap
                        maximumLineCount: card.preview ? 2 : 4
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        visible: text.length > 0
                        text: card.body
                        textFormat: Text.PlainText
                        color: theme.textMedium
                        font.pixelSize: theme.fontSizeLg
                        wrapMode: Text.Wrap
                        maximumLineCount: card.preview ? 3 : 8
                        elide: Text.ElideRight
                    }
                }
            }
        }
        ActionButton {
            id: dismissButton
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: theme.spacingSm
            width: theme.minTarget
            height: theme.minTarget
            focusPolicy: card.preview ? Qt.NoFocus : Qt.StrongFocus
            glyph: ""
            accessibleLabel: "Descartar aviso de " + card.app
            flatSurface: true
            onActiveFocusChanged: if (activeFocus) card.remember(true)
            onClicked: card.discard()
        }
    }

    FocusScope {
        id: toastCardContainer
        anchors.top: parent.top
        anchors.topMargin: root.topInset
        anchors.right: parent.right
        anchors.rightMargin: theme.islandMargin
        width: root.panelWidth - 2 * root.panelInset
        height: toast.implicitHeight
        visible: root.toastVisible

        HoverHandler { id: toastHover }
        LiquidGlass {
            anchors.fill: parent
            radius: theme.radiusCard
            reading: true
        }
        Notice {
            id: toast
            anchors.fill: parent
            preview: true
            notice: root.toastNotif
        }
    }

    Item {
        id: fullCenterContainer
        anchors.top: parent.top
        anchors.topMargin: root.topInset
        anchors.bottom: parent.bottom
        anchors.bottomMargin: theme.islandMargin
        anchors.right: parent.right
        anchors.rightMargin: theme.islandMargin
        width: root.panelWidth
        visible: root.open

        LiquidGlass {
            anchors.fill: parent
            radius: theme.radiusIsland
            reading: true
        }
        MouseArea { anchors.fill: parent }

        Column {
            id: emptyState
            anchors.centerIn: parent
            spacing: theme.spacingMd
            visible: root.notifCount === 0
            Accessible.role: Accessible.StaticText
            Accessible.name: "Nenhuma notificação"
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: ""
                color: theme.textMedium
                font.family: theme.symbolFont
                font.pixelSize: theme.minTarget
            }
            Text {
                text: emptyState.Accessible.name
                color: theme.textStrong
                font.pixelSize: theme.fontSizeXl
            }
        }

        Flickable {
            id: scroll
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: footer.top
            anchors.margins: root.panelInset
            contentHeight: listColumn.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            Controls.ScrollBar.vertical: Controls.ScrollBar {}
            Column {
                id: listColumn
                width: parent.width
                spacing: theme.spacingMd
                Repeater {
                    id: cards
                    model: root.open ? root.notifList : []
                    delegate: Notice {
                        required property var modelData
                        required property int index
                        position: index
                        notice: modelData
                        width: listColumn.width
                    }
                }
            }
        }

        Item {
            id: footer
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: root.panelInset
            height: clearButton.implicitHeight + root.panelInset
            visible: root.notifCount > 0
            Rectangle {
                width: parent.width
                height: 1
                color: theme.glassBorder
            }
            Text {
                anchors.left: parent.left
                anchors.verticalCenter: clearButton.verticalCenter
                text: root.notifCount === 1 ? "1 aviso" : root.notifCount + " avisos"
                color: theme.textMedium
                font.pixelSize: theme.fontSizeLg
            }
            ActionButton {
                id: clearButton
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                glyph: ""
                text: "Limpar todos"
                outlined: true
                onClicked: if (root.notifMod) root.notifMod.dismissAll()
            }
        }
    }
}
