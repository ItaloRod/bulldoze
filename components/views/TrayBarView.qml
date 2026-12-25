pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import ".."

Item {
    id: root

    property var notifications
    property var toggleNotifications
    property var network
    property var audio
    property real availableWidth: 360
    property bool reduceMotion: false
    property bool overflowOpen: false
    signal overflowRequested(bool opened)
    signal settingsRequested(string tab)

    property int menuOpenCount: 0
    readonly property bool isAnyMenuOpen: menuOpenCount > 0
    readonly property alias overflowContainer: overflow
    property var trayModel: SystemTray.items
    readonly property var items: trayModel ? trayModel.values : []
    readonly property int itemCount: items.length
    readonly property int count: notifications ? notifications.count : 0
    readonly property int cell: theme.minTarget
    readonly property int step: cell + theme.spacingXs
    readonly property int paddingLeft: theme.spacingSm
    readonly property int paddingRight: theme.spacingSm
    // Reserve the bell, the divider and (if needed) the overflow button before
    // distributing remaining space to status controls and application icons.
    readonly property int bellWidth: cell + theme.spacingSm
    readonly property int baseWidth: paddingLeft + paddingRight + bellWidth + 1 + theme.spacingXs
    readonly property int slotsFit: Math.floor((availableWidth - baseWidth) / step)
    readonly property bool hasOverflow: itemCount + 2 > slotsFit
    readonly property bool compact: slotsFit < (hasOverflow ? 3 : 2)
    readonly property int shownCount: compact ? 0 : Math.min(itemCount, Math.max(0, slotsFit - 2 - (hasOverflow ? 1 : 0)))
    readonly property int idealWidth: compact ? bellWidth + cell + 2 * theme.spacingSm
                                             : baseWidth + step * (shownCount + 2 + (hasOverflow ? 1 : 0))
    readonly property string wifiLabel: !network || !network.hardwareEnabled ? "Wi-Fi indisponível"
                                        : !network.enabled ? "Wi-Fi desligado"
                                        : network.isConnecting ? "Wi-Fi conectando"
                                        : network.ssid ? "Wi-Fi " + network.ssid : "Wi-Fi desconectado"
    readonly property string wifiIcon: network && network.enabled && network.ssid ? "" : "󰖪"
    readonly property string audioLabel: audio ? "Som, " + audio.label : "Som indisponível"

    implicitWidth: idealWidth
    implicitHeight: theme.notchHeight

    Theme { id: theme }

    function openOverflow() { overflowRequested(true) }
    function closeOverflow() { overflowRequested(false) }

    function openSettings(tab) {
        if (overflowOpen) closeOverflow()
        settingsRequested(tab)
    }

    onOverflowOpenChanged: {
        if (overflowOpen) Qt.callLater(() => {
            if (root.overflowOpen) wifiEntry.forceActiveFocus(Qt.TabFocusReason)
        })
    }

    Keys.onEscapePressed: root.closeOverflow()

    component TrayButton: Controls.Button {
        id: button
        property string glyph
        property string label
        property string imageSource
        property bool expanded: false
        implicitWidth: root.cell
        implicitHeight: expanded ? 42 : root.cell
        padding: 0
        focusPolicy: expanded ? Qt.StrongFocus : Qt.NoFocus
        Accessible.name: label
        hoverEnabled: true
        Keys.onReturnPressed: click()
        Keys.onEnterPressed: click()
        onActiveFocusChanged: {
            if (expanded && activeFocus) {
                const y0 = mapToItem(menuColumn, 0, 0).y
                menuScroll.contentY = Math.max(0, Math.min(y0, Math.max(menuScroll.contentY, y0 + height - menuScroll.height)))
            }
        }
        background: Rectangle {
            color: button.down ? theme.activeFill : button.hovered ? theme.hoverFill : "transparent"
            border.width: button.visualFocus ? 2 : 0
            border.color: theme.focusColor
            radius: theme.radiusItem
            Behavior on color { enabled: !root.reduceMotion; ColorAnimation { duration: theme.animDurationMicro } }
        }
        contentItem: Item {
            IconImage {
                id: appIcon
                x: (root.cell - width) / 2
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: theme.iconSizeXl
                source: button.imageSource
                visible: button.imageSource.length > 0 && status === Image.Ready
            }
            Text {
                anchors.centerIn: appIcon
                visible: !appIcon.visible
                text: button.glyph
                font.family: theme.symbolFont
                color: theme.textStrong
                font.pixelSize: theme.iconSizeLg
                Accessible.ignored: true
            }
            Text {
                visible: button.expanded
                anchors.left: appIcon.right
                anchors.leftMargin: theme.spacingMd
                anchors.right: parent.right
                anchors.rightMargin: theme.spacingSm
                anchors.verticalCenter: parent.verticalCenter
                text: button.label
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: theme.textStrong
                font.pixelSize: theme.fontSizeLg
                Accessible.ignored: true
            }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
    }

    component TrayApp: TrayButton {
        id: tile
        required property var modelData
        label: modelData.title || modelData.tooltipTitle || modelData.id || "Aplicativo"
        glyph: ""
        imageSource: {
            const icon = modelData.icon
            if (!icon) return ""
            if (icon.startsWith("/") || icon.startsWith("file://") || icon.startsWith("image://")) return icon
            return Quickshell.iconPath(icon, true)
        }
        function showMenu() {
            if (modelData.hasMenu && modelData.menu) appMenu.open()
            else modelData.secondaryActivate()
        }
        onClicked: {
            if (modelData.onlyMenu) showMenu()
            else {
                modelData.activate()
                if (expanded) root.closeOverflow()
            }
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && event.modifiers & Qt.ShiftModifier)) {
                tile.showMenu()
                event.accepted = true
            }
        }
        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: tile.showMenu()
        }
        QsMenuAnchor {
            id: appMenu
            menu: tile.modelData.hasMenu ? tile.modelData.menu : null
            anchor.item: tile
            onOpened: root.menuOpenCount++
            onClosed: root.menuOpenCount = Math.max(0, root.menuOpenCount - 1)
        }
    }

    Row {
        anchors.centerIn: parent
        spacing: theme.spacingXs
        Repeater {
            model: root.items.slice(0, root.shownCount)
            TrayApp {}
        }
        TrayButton {
            visible: root.hasOverflow
            label: "Mais itens da bandeja"
            glyph: ""
            onClicked: root.overflowRequested(!root.overflowOpen)
        }
        TrayButton {
            visible: !root.compact
            label: root.wifiLabel
            glyph: root.wifiIcon
            onClicked: root.openSettings("wifi")
        }
        TrayButton {
            visible: !root.compact
            label: root.audioLabel
            glyph: root.audio ? root.audio.icon : "󰖁"
            onClicked: root.openSettings("sound")
        }
        Rectangle {
            visible: !root.compact
            width: 1
            height: 18
            anchors.verticalCenter: parent.verticalCenter
            color: theme.glassBorderStrong
        }
        TrayButton {
            width: root.bellWidth
            glyph: ""
            label: root.count === 1 ? "1 notificação" : root.count + " notificações"
            onClicked: if (root.toggleNotifications) root.toggleNotifications()
            Rectangle {
                anchors.top: parent.top
                anchors.right: parent.right
                visible: root.count > 0
                width: Math.max(height, badge.implicitWidth + 6)
                height: 17
                radius: height / 2
                color: theme.focusColor
                Text {
                    id: badge
                    anchors.centerIn: parent
                    text: root.count
                    color: theme.ink
                    font.pixelSize: theme.fontSizeSm
                    font.bold: true
                    Accessible.ignored: true
                }
            }
        }
    }

    Item {
        id: overflow
        visible: root.overflowOpen
        anchors.top: parent.bottom
        anchors.topMargin: theme.spacingSm
        anchors.right: parent.right
        width: Math.min(280, (root.Window.window ? root.Window.window.width : 300) - 2 * theme.islandMargin)
        height: Math.min(menuColumn.implicitHeight + 2 * theme.spacingMd, (root.Window.window ? root.Window.window.height : 480) * 0.7)
        LiquidGlass {
            anchors.fill: parent
            radius: theme.radiusCard
            reading: true
        }
        Flickable {
            id: menuScroll
            anchors.fill: parent
            anchors.margins: theme.spacingMd
            contentHeight: menuColumn.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            Controls.ScrollBar.vertical: Controls.ScrollBar {}
            Column {
                id: menuColumn
                width: parent.width
                TrayButton {
                    id: wifiEntry
                    width: parent.width
                    expanded: true
                    label: root.wifiLabel
                    glyph: root.wifiIcon
                    onClicked: root.openSettings("wifi")
                }
                TrayButton {
                    width: parent.width
                    expanded: true
                    label: root.audioLabel
                    glyph: root.audio ? root.audio.icon : "󰖁"
                    onClicked: root.openSettings("sound")
                }
                Repeater {
                    model: root.overflowOpen ? root.items : []
                    TrayApp {
                        width: menuColumn.width
                        expanded: true
                    }
                }
            }
        }
    }
}
