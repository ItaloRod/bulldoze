pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Quickshell
import ".."

Flickable {
    id: page
    required property var network
    required property var bluetooth
    required property var audio
    required property var appearance
    property var userProfile
    required property string category
    signal navigate(string tab)
    signal search()
    signal lock()
    signal power(string title, string description, string command, string icon)

    Theme { id: theme }
    readonly property bool single: width < 445
    readonly property bool home: category === "home"
    readonly property string wifiStatus: !network?.hardwareEnabled ? "Indisponível"
        : !network.enabled ? "Desligado" : network.isConnecting ? "Conectando…"
        : network.ssid ? network.ssid + " · conectada" : "Desconectado"
    readonly property string btStatus: !bluetooth?.available ? "Indisponível"
        : !bluetooth.enabled ? "Desligado" : bluetooth.isConnecting ? "Conectando…"
        : bluetooth.hasConnectedDevices ? bluetooth.label : "Sem dispositivos"

    clip: true
    contentWidth: width
    contentHeight: content.implicitHeight + 12
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar {
        policy: page.contentHeight > page.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
        width: 4
    }
    onCategoryChanged: contentY = 0
    property Item returnTarget: null
    function focusStart() {
        contentY = 0
        if (!home) return
        const target = returnTarget || searchButton
        returnTarget = null
        target.forceActiveFocus(Qt.TabFocusReason)
    }
    Connections {
        target: page.Window.window
        function onActiveFocusItemChanged() {
            const item = page.Window.window?.activeFocusItem
            if (!item || !page.visible) return
            let owner = item
            while (owner && owner !== content) owner = owner.parent
            if (!owner) return
            const y = item.mapToItem(content, 0, 0).y
            if (y < page.contentY) page.contentY = Math.max(0, y - 4)
            else if (y + item.height > page.contentY + page.height)
                page.contentY = Math.max(0, Math.min(page.contentHeight - page.height, y + item.height - page.height + 4))
        }
    }

    function openTab(tab, target) {
        returnTarget = target
        navigate(tab)
    }

    component Tile: ActionButton {
        id: tile
        property string detail: ""
        property bool connected: false
        property bool checkedMark: false
        accessibleLabel: text + (detail ? ", " + detail : "") + (checkedMark ? ", em uso" : "")
        height: detail ? 78 : 56
        corner: theme.radiusCard
        contentItem: Item {
            Rectangle {
                id: circle
                anchors.left: parent.left
                anchors.leftMargin: tile.detail ? 12 : 8
                anchors.verticalCenter: parent.verticalCenter
                width: 40
                height: 40
                radius: 20
                color: tile.connected ? theme.focusColor : tile.detail ? theme.itemFill : "transparent"
                Text {
                    anchors.centerIn: parent
                    font.family: theme.symbolFont
                    text: tile.glyph
                    font.pixelSize: 19
                    color: tile.connected ? theme.ink : theme.textStrong
                }
            }
            Column {
                anchors.left: circle.right
                anchors.leftMargin: tile.detail ? 12 : 6
                anchors.right: endIcon.left
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Text {
                    width: parent.width
                    text: tile.text
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    color: theme.textStrong
                }
                Text {
                    width: parent.width
                    visible: tile.detail !== ""
                    text: tile.detail
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: 13
                    color: theme.textMedium
                }
            }
            Text {
                id: endIcon
                anchors.right: parent.right
                anchors.rightMargin: 17
                anchors.verticalCenter: parent.verticalCenter
                text: tile.checkedMark ? "" : ""
                font.family: theme.symbolFont
                font.pixelSize: tile.checkedMark ? 18 : 13
                color: tile.checkedMark ? theme.focusColor : theme.textMedium
            }
        }
    }

    Column {
        id: content
        width: page.width
        spacing: 12

        ActionButton {
            id: profileCard
            visible: page.home
            width: parent.width
            height: 115
            corner: 14
            accessibleLabel: "Abrir perfil e sistema"
            onClicked: page.openTab("profile", profileCard)
            background: Rectangle {
                radius: 14
                color: "#68202B34"
                border.color: profileCard.visualFocus ? theme.focusColor : theme.glassBorder
                border.width: profileCard.visualFocus ? 2 : 1
                clip: true
                Image {
                    anchors.fill: parent
                    source: "file://" + Quickshell.env("HOME") + "/.cache/bulldoze/Wallpaper_greeter.png"
                    fillMode: Image.PreserveAspectCrop
                    opacity: 0.45
                    asynchronous: true
                }
                Rectangle { anchors.fill: parent; color: "#660B1721"; radius: 14 }
            }
            contentItem: Item {
                Rectangle {
                    id: avatarCircle
                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    width: 70; height: 70; radius: 35
                    color: "#66303F50"
                    border.width: 2; border.color: theme.focusColor
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: page.userProfile?.hasAvatar ? "file://" + page.userProfile.avatarPath : ""
                        fillMode: Image.PreserveAspectCrop
                        visible: status === Image.Ready && !page.userProfile?.privacyMode
                    }
                    Text {
                        anchors.centerIn: parent
                        text: ""; font.family: theme.symbolFont; font.pixelSize: 27
                        color: theme.textStrong
                        visible: !page.userProfile?.hasAvatar || page.userProfile?.privacyMode
                    }
                }
                Column {
                    anchors.left: avatarCircle.right; anchors.leftMargin: 14
                    anchors.right: parent.right; anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: page.userProfile?.privacyMode ? "Perfil e sistema" : (page.userProfile?.displayName || "Usuário")
                        color: theme.textStrong; font.pixelSize: 15; font.weight: Font.Medium
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: page.userProfile?.privacyMode ? "Perfil e sistema" : ("@" + (page.userProfile?.hostName || "bulldoze"))
                        color: theme.textMedium; font.pixelSize: 13
                    }
                    Text { text: "Bulldoze • Perfil e sistema"; color: theme.textMedium; font.pixelSize: 12 }
                }
            }
        }

        ActionButton {
            id: searchButton
            visible: page.home
            width: parent.width
            height: 50
            accessibleLabel: "Buscar aplicativos"
            outlined: true
            onClicked: page.search()
            contentItem: Item {
                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    color: theme.textStrong
                    font.family: theme.symbolFont
                    font.pixelSize: 18
                    text: ""
                }
                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 52
                    anchors.verticalCenter: parent.verticalCenter
                    color: theme.textMedium
                    font.pixelSize: 14
                    text: "Buscar aplicativos"
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    color: theme.textMedium
                    font.family: theme.symbolFont
                    font.pixelSize: 13
                    text: ""
                }
            }
        }

        Grid {
            visible: page.home
            width: parent.width
            columns: page.single ? 1 : 2
            spacing: 12
            Tile {
                width: page.single ? parent.width : (parent.width - 12) / 2
                glyph: ""
                text: "Wi-Fi"
                detail: page.wifiStatus
                connected: !!(page.network?.available && page.network.ssid)
                onClicked: page.openTab("wifi", this)
            }
            Tile {
                width: page.single ? parent.width : (parent.width - 12) / 2
                glyph: ""
                text: "Bluetooth"
                detail: page.btStatus
                connected: !!page.bluetooth?.hasConnectedDevices
                onClicked: page.openTab("bluetooth", this)
            }
        }

        Rectangle {
            visible: page.home || page.category === "sound"
            width: parent.width
            height: 64
            radius: theme.radiusCard
            color: page.home ? theme.itemFill : "transparent"
            border.color: page.home ? theme.glassBorder : "transparent"
            VolumeControl {
                id: volumeControl
                anchors.fill: parent
                anchors.margins: 10
                audio: page.audio
                compact: page.home
                onDetailsRequested: page.openTab("sound", volumeControl.detailsButton)
            }
        }

        Text {
            visible: page.category === "sound"
            text: page.audio?.availableSinks.length ? "Saída de som" : "Nenhuma saída disponível"
            color: theme.textMedium
            font.pixelSize: 14
        }
        Repeater {
            model: page.category === "sound" ? page.audio?.availableSinks ?? [] : []
            Tile {
                required property var modelData
                width: content.width
                text: modelData.name
                glyph: modelData.icon || ""
                selected: modelData.isDefault
                checkedMark: selected
                onClicked: if (!selected) page.audio.setDefaultSink(modelData.id)
            }
        }
        Grid {
            visible: page.home
            width: parent.width
            columns: page.single ? 1 : 2
            spacing: 12
            Tile {
                width: page.single ? parent.width : (parent.width - 12) / 2
                text: "Papel de parede"
                glyph: ""
                onClicked: page.openTab("wallpaper", this)
            }
            Tile {
                width: page.single ? parent.width : (parent.width - 12) / 2
                text: "Jogos"
                glyph: ""
                onClicked: page.openTab("gaming", this)
            }
        }
        Rectangle {
            visible: page.home
            width: parent.width
            height: 1
            color: theme.glassBorder
        }
        Flow {
            visible: page.home
            width: parent.width
            spacing: 4
            ActionButton {
                width: Math.max(143, (parent.width - 8) / 3)
                flatSurface: true
                text: "Calendário"
                glyph: ""
                onClicked: page.openTab("calendar", this)
            }
            ActionButton {
                width: Math.max(135, (parent.width - 8) / 3)
                flatSurface: true
                text: "Bloquear"
                glyph: ""
                onClicked: page.lock()
            }
            ActionButton {
                width: Math.max(118, (parent.width - 8) / 3)
                flatSurface: true
                text: "Energia"
                glyph: ""
                onClicked: page.openTab("power", this)
            }
        }
        Text {
            visible: page.home
            text: "Acessibilidade"
            font.pixelSize: 15
            font.weight: Font.Medium
            color: theme.textStrong
        }
        Switch {
            id: motionSwitch
            visible: page.home
            background: Rectangle {
                color: "transparent"
                radius: theme.radiusItem
                border.color: motionSwitch.visualFocus ? theme.focusColor : "transparent"
                border.width: 2
            }
            width: parent.width
            text: "Reduzir movimento"
            palette.windowText: theme.textStrong
            palette.highlight: theme.focusColor
            checked: page.appearance?.reduceMotion ?? false
            onToggled: page.appearance.setMotionReduced(checked)
        }
        Switch {
            id: hoverSwitch
            visible: page.home
            background: Rectangle {
                color: "transparent"
                radius: theme.radiusItem
                border.color: hoverSwitch.visualFocus ? theme.focusColor : "transparent"
                border.width: 2
            }
            width: parent.width
            text: "Abrir ao repousar o ponteiro"
            palette.windowText: theme.textStrong
            palette.highlight: theme.focusColor
            checked: page.appearance?.openOnHover ?? true
            onToggled: page.appearance.setHoverEnabled(checked)
        }

        Repeater {
            model: page.category === "power" ? [
                { name: "Encerrar sessão", description: "Encerrar a sessão deste usuário?", action: "hyprctl dispatch exit || loginctl terminate-user $USER", icon: "" },
                { name: "Reiniciar", description: "Reiniciar o computador?", action: "systemctl reboot", icon: "" },
                { name: "Desligar", description: "Desligar o computador?", action: "systemctl poweroff", icon: "" }
            ] : []
            Tile {
                required property var modelData
                width: content.width
                text: modelData.name
                glyph: modelData.icon
                onClicked: page.power(text, modelData.description, modelData.action, glyph)
            }
        }
    }
}
