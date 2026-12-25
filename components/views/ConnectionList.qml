pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import ".."

Flickable {
    id: root

    required property var network
    required property var bluetooth
    required property bool wifi
    readonly property var service: wifi ? network : bluetooth
    readonly property bool available: !!service && (wifi ? service.hardwareEnabled : service.available)
    readonly property bool powered: available && service.enabled
    readonly property bool busy: powered && (service.isConnecting || (wifi && service.isScanning))
    readonly property var devices: {
        if (!powered) return []
        if (wifi) return network.availableNetworks
        const paired = bluetooth.pairedDevices
        const addresses = new Set(paired.map(device => device.mac))
        return paired.concat(bluetooth.discoveredDevices.filter(device => !addresses.has(device.mac)))
    }
    property string editing: ""

    clip: true
    contentWidth: width
    contentHeight: body.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
    Theme { id: theme }

    function reveal(item) {
        const pos = item.mapToItem(body, 0, 0).y
        contentY = Math.max(0, Math.min(pos, Math.max(contentY, pos + item.height - height)))
    }

    // A quebra das linhas pode mudar a posição do foco após redimensionar.
    function revealFocus() {
        const item = root.Window.window?.activeFocusItem
        for (let ancestor = item; ancestor; ancestor = ancestor.parent) {
            if (ancestor === body) {
                root.reveal(item)
                return
            }
        }
    }

    onContentHeightChanged: Qt.callLater(revealFocus)
    onHeightChanged: Qt.callLater(revealFocus)
    onVisibleChanged: if (!visible) editing = ""
    Component.onDestruction: if (!wifi && bluetooth?.isScanning) bluetooth.stopScan()
    onWifiChanged: {
        editing = ""
        contentY = 0
    }

    component ControlButton: ActionButton {
        onActiveFocusChanged: if (activeFocus) root.reveal(this)
    }

    component Caption: Text {
        color: theme.textMedium
        font.pixelSize: theme.fontSizeLg
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
    }

    Column {
        id: body
        width: root.width - (root.contentHeight > root.height ? theme.spacingSm : 0)
        spacing: theme.spacingSm

        RowLayout {
            width: parent.width
            spacing: theme.spacingSm

            Caption {
                Layout.fillWidth: true
                text: !root.available ? "Adaptador indisponível" : !root.powered ? "Desligado"
                    : root.service.isScanning ? "Buscando…" : root.wifi ? "Wi-Fi ligado" : "Bluetooth ligado"
            }

            ControlButton {
                visible: root.powered
                enabled: !root.busy
                glyph: !root.wifi && root.service.isScanning ? "" : ""
                accessibleLabel: root.wifi ? "Atualizar redes" : root.bluetooth?.isScanning ? "Parar busca" : "Buscar dispositivos"
                onClicked: {
                    root.editing = ""
                    if (root.wifi) root.network.scanNetworks(true)
                    else if (root.bluetooth.isScanning) root.bluetooth.stopScan()
                    else root.bluetooth.startScan()
                }
            }

            ControlButton {
                visible: root.available
                enabled: !root.busy
                text: root.powered ? "Desligar" : "Ligar"
                accessibleLabel: text + (root.wifi ? " Wi-Fi" : " Bluetooth")
                onClicked: root.service.toggle()
            }
        }

        Caption {
            width: parent.width
            visible: root.powered && !!text
            text: root.service?.scanError || ""
        }

        Caption {
            width: parent.width
            visible: root.powered && !root.service.isScanning && !root.devices.length && !root.service.scanError
            text: root.wifi ? "Nenhuma rede encontrada." : "Use a busca para encontrar dispositivos próximos."
        }

        Repeater {
            model: root.devices

            Rectangle {
                id: card
                required property var modelData
                readonly property string key: root.wifi ? modelData.ssid : modelData.mac
                readonly property string label: root.wifi ? key : modelData.name || key
                readonly property bool paired: !root.wifi && modelData.connected !== undefined
                readonly property bool connected: root.wifi ? key === root.network.ssid : !!modelData.connected
                readonly property bool secured: root.wifi && !!modelData.security && !/^(--|open)$/i.test(modelData.security)
                readonly property bool pending: root.service.actionTarget === key && root.service.isConnecting
                readonly property bool failed: root.service.actionTarget === key && !!root.service.lastError
                readonly property bool editing: root.wifi && root.editing === key
                readonly property string operation: connected ? "disconnect" : root.wifi || paired ? "connect" : "pair"
                readonly property bool compact: width < 370

                width: body.width
                height: details.implicitHeight + theme.spacingXxl
                radius: theme.radiusCard
                color: editing || failed ? theme.hoverFill : theme.itemFill
                border.color: editing || failed ? theme.glassBorderStrong : theme.glassBorderSubtle

                function perform(kind) {
                    if (root.busy) return
                    root.editing = ""
                    root.service.dismissNotice()
                    if (root.wifi) {
                        if (kind === "disconnect") root.network.disconnectCurrent()
                        else if (secured) {
                            root.editing = key
                            Qt.callLater(() => {
                                if (card.editing) password.forceActiveFocus(Qt.TabFocusReason)
                            })
                        } else root.network.connectToNetwork(key, "")
                    } else if (kind === "remove") root.bluetooth.removeDevice(key)
                    else if (kind === "pair") root.bluetooth.pairDevice(key)
                    else if (kind === "disconnect") root.bluetooth.disconnectDevice(key)
                    else root.bluetooth.connectDevice(key)
                }

                function cancel() {
                    root.editing = ""
                    root.service.dismissNotice()
                    primary.forceActiveFocus(Qt.TabFocusReason)
                }

                function submit() {
                    if (root.busy || !editing) return
                    root.network.connectToNetwork(key, password.text)
                    root.editing = ""
                }

                onPendingChanged: if (pending && password.activeFocus) root.forceActiveFocus()
                onEditingChanged: if (!editing) password.clear()
                onFailedChanged: if (failed && visible) Qt.callLater(() => {
                    if (card.failed && card.visible) retry.forceActiveFocus(Qt.TabFocusReason)
                })

                Column {
                    id: details
                    x: theme.spacingMd
                    y: theme.spacingMd
                    width: parent.width - 2 * x
                    spacing: theme.spacingMd

                    GridLayout {
                        width: parent.width
                        columns: card.compact ? 1 : 2
                        columnSpacing: theme.spacingSm
                        rowSpacing: theme.spacingSm

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: theme.spacingMd

                            Text {
                                text: root.wifi ? "" : card.modelData.icon || ""
                                font.family: theme.symbolFont
                                font.pixelSize: theme.iconSizeXl
                                color: theme.textStrong
                                Accessible.ignored: true
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: theme.spacingXs

                                Caption {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: card.label
                                    font.pixelSize: theme.fontSizeXl
                                    font.weight: Font.DemiBold
                                    color: theme.textStrong
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }

                                Caption {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    visible: !card.failed && !card.editing
                                    font.pixelSize: theme.fontSizeMd
                                    text: card.pending ? "Aguarde…"
                                        : !root.wifi ? (card.connected ? "Conectado" : card.paired ? "Pareado" : card.key)
                                        : card.connected ? "Conectada" + (root.network.currentIp ? " · " + root.network.currentIp : "")
                                        : card.modelData.signal + "% · " + (card.secured ? card.modelData.security : "Aberta")
                                    color: card.connected ? theme.focusColor : theme.textMedium
                                }
                            }
                            Text {
                                visible: card.secured
                                text: ""
                                font.family: theme.symbolFont
                                font.pixelSize: theme.iconSizeMd
                                color: theme.textMedium
                                Accessible.name: "Rede protegida"
                            }
                        }

                        RowLayout {
                            visible: !card.editing && !card.failed && !card.pending
                            spacing: theme.spacingSm
                            ControlButton {
                                id: primary
                                enabled: !root.busy
                                text: card.connected ? "Desconectar" : card.operation === "pair" ? "Parear" : "Conectar"
                                accessibleLabel: text + " " + card.label
                                onClicked: card.perform(card.operation)
                            }
                            ControlButton {
                                visible: card.paired
                                enabled: !root.busy
                                glyph: ""
                                accessibleLabel: "Remover " + card.label
                                onClicked: card.perform("remove")
                            }
                        }
                    }

                    Caption {
                        width: parent.width
                        visible: card.failed
                        text: card.failed ? root.service.lastError : ""
                        color: theme.textStrong
                    }

                    RowLayout {
                        width: parent.width
                        visible: card.editing
                        spacing: theme.spacingSm

                        TextField {
                            id: password
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            implicitHeight: Math.max(40, contentHeight + theme.spacingMd)
                            placeholderText: "Senha da rede"
                            placeholderTextColor: theme.textMedium
                            color: theme.textStrong
                            echoMode: revealButton.checked ? TextInput.Normal : TextInput.Password
                            font.pixelSize: theme.fontSizeLg
                            Accessible.name: "Senha de " + card.label
                            background: Rectangle {
                                color: theme.itemFill
                                radius: theme.radiusItem
                                border.color: password.activeFocus ? theme.focusColor : theme.glassBorderStrong
                                border.width: password.activeFocus ? 2 : 1
                            }
                            onActiveFocusChanged: if (activeFocus) root.reveal(card)
                            Keys.onEscapePressed: card.cancel()
                            onAccepted: card.submit()
                        }
                        ControlButton {
                            id: revealButton
                            checkable: true
                            glyph: checked ? "" : ""
                            accessibleLabel: checked ? "Ocultar senha" : "Mostrar senha"
                            onVisibleChanged: if (!visible) checked = false
                        }
                    }

                    Flow {
                        width: parent.width
                        visible: card.failed || card.editing
                        spacing: theme.spacingSm
                        ControlButton {
                            id: retry
                            text: card.failed ? "Tentar novamente" : "Conectar"
                            bright: true
                            enabled: !root.busy
                            onClicked: {
                                if (card.failed) card.perform(root.service.actionType)
                                else card.submit()
                            }
                        }
                        ControlButton {
                            text: "Cancelar"
                            onClicked: card.cancel()
                        }
                    }
                }
            }
        }
    }
}
