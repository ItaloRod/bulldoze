pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Effects

// Shared presentation. Only the controller can authenticate or change power state.
FocusScope {
    id: card

    required property date now
    required property string displayName
    required property bool busy
    required property string errorMessage
    property url avatar
    property bool login: false
    property bool reduceMotion: false
    property var users: []
    property var sessions: []
    property int userIndex: 0
    property int sessionIndex: 0

    signal submit(string password)
    signal selectUser(int index)
    signal selectSession(int index)
    signal powerRequested(string action)

    property bool powerOpen: false
    property int powerIndex: -1
    readonly property var powerOptions: [
        { label: "Suspender", command: "suspend" },
        { label: "Reiniciar", command: "reboot" },
        { label: "Desligar", command: "poweroff" }
    ]
    readonly property var selectedPower: powerOptions[powerIndex] || null
    readonly property int inset: Math.min(28, Math.round(width * 0.07))

    anchors.centerIn: parent
    width: Math.max(0, Math.min(422, parent.width - 2 * theme.islandMargin))
    height: Math.max(0, Math.min(Math.max(381, form.implicitHeight + 38), parent.height - 2 * theme.islandMargin))
    focus: true

    Theme { id: theme }

    function clearSecret() {
        password.clear()
        reveal.checked = false
    }

    function focusPassword() {
        password.forceActiveFocus()
    }

    function send() {
        if (busy || powerOpen || !password.text.length) {
            focusPassword()
            return
        }
        submit(password.text)
        clearSecret()
    }

    function closePower() {
        powerIndex = -1
        powerOpen = false
        focusPassword()
    }

    onUserIndexChanged: clearSecret()
    onSessionIndexChanged: clearSecret()
    onBusyChanged: {
        clearSecret()
        if (powerOpen) closePower()
        if (!busy) focusPassword()
    }
    onErrorMessageChanged: if (errorMessage.length && !busy) focusPassword()
    Keys.onEscapePressed: {
        if (powerOpen) closePower()
        else {
            clearSecret()
            focusPassword()
        }
    }
    Component.onCompleted: {
        focusPassword()
        if (!login && !reduceMotion) intro.start()
    }

    NumberAnimation {
        id: intro
        target: card
        property: "opacity"
        from: 0
        to: 1
        duration: theme.animDurationFast
    }

    LiquidGlass {
        anchors.fill: parent
        radius: theme.radiusIslandLarge
        fillColor: theme.readingFill
    }

    // Keep the focused item in view on small displays and high-scale layouts.
    Flickable {
        id: viewport
        anchors.fill: parent
        anchors.margins: card.inset
        anchors.topMargin: 18
        anchors.bottomMargin: 18
        clip: true
        contentWidth: width
        contentHeight: card.powerOpen ? power.implicitHeight : form.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        function showFocus() {
            const item = card.Window.window?.activeFocusItem
            if (!item || !card.activeFocus) return
            const pos = item.mapToItem(contentItem, 0, 0)
            const end = pos.y + item.height
            if (pos.y < contentY) contentY = Math.max(pos.y, 0)
            else if (end > contentY + height) contentY = Math.max(0, end - height)
        }

        Connections {
            target: card.Window.window
            function onActiveFocusItemChanged() { viewport.showFocus() }
        }

        Column {
            id: form
            width: viewport.width
            visible: !card.powerOpen
            spacing: 7

            Column {
                width: parent.width
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    font.pixelSize: 49
                    font.bold: true
                    color: theme.textStrong
                    text: card.now.toLocaleTimeString(Qt.locale("pt_BR"), "HH:mm")
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    font.pixelSize: 16
                    color: theme.textMedium
                    text: {
                        const date = card.now.toLocaleDateString(Qt.locale("pt_BR"), "dddd, d 'de' MMMM")
                        return date.charAt(0).toUpperCase() + date.slice(1)
                    }
                }
                Item { width: 1; height: theme.spacingSm }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: theme.spacingSm
                height: 42

                Rectangle {
                    id: avatar
                    anchors.verticalCenter: parent.verticalCenter
                    width: 38
                    height: width
                    radius: width / 2
                    color: theme.activeFill
                    Text {
                        anchors.centerIn: parent
                        visible: picture.status !== Image.Ready
                        text: ""
                        font.family: theme.symbolFont
                        font.pixelSize: 18
                        color: theme.textStrong
                    }
                    Image {
                        id: picture
                        anchors.fill: parent
                        source: card.avatar
                        fillMode: Image.PreserveAspectCrop
                        visible: status === Image.Ready
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: avatarMask
                        }
                    }
                    Rectangle {
                        id: avatarMask
                        anchors.fill: parent
                        radius: width / 2
                        visible: false
                        layer.enabled: true
                    }
                }
                Text {
                    visible: !card.login
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, Math.max(0, form.width - 50))
                    text: card.displayName
                    textFormat: Text.PlainText
                    font.pixelSize: 19
                    font.weight: Font.DemiBold
                    color: theme.textStrong
                    elide: Text.ElideRight
                }
                Picker {
                    id: userChoice
                    visible: card.login
                    width: Math.max(0, Math.min(form.width - 50, Math.max(110, userMetrics.advanceWidth + 52)))
                    model: card.users
                    currentIndex: card.userIndex
                    textRole: "displayName"
                    displayText: card.displayName
                    Accessible.name: "Conta de usuário"
                    onActivated: index => {
                        card.selectUser(index)
                        card.focusPassword()
                    }
                    TextMetrics {
                        id: userMetrics
                        font: userChoice.font
                        text: card.displayName
                    }
                }
            }

            Picker {
                id: sessionChoice
                visible: card.login
                anchors.horizontalCenter: parent.horizontalCenter
                model: card.sessions
                currentIndex: card.sessionIndex
                textRole: "name"
                displayText: currentText || "Sem sessão disponível"
                Accessible.name: "Sessão"
                width: Math.min(form.width, Math.max(200, sessionMetrics.advanceWidth + 56))
                onActivated: index => {
                    card.selectSession(index)
                    card.focusPassword()
                }
                TextMetrics {
                    id: sessionMetrics
                    font: sessionChoice.font
                    text: sessionChoice.displayText
                }
            }
            Text {
                visible: !card.login
                width: parent.width
                height: 42
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
                color: theme.textMedium
                font.pixelSize: 16
                text: "   Sessão bloqueada"
            }

            Item { width: 1; height: 5 }

            Rectangle {
                width: parent.width
                height: 48
                radius: height / 2
                color: theme.itemFill
                border.width: password.activeFocus || card.errorMessage ? 2 : 1
                border.color: card.errorMessage ? message.color : (password.activeFocus ? theme.focusColor : theme.glassBorderStrong)
                TextField {
                    id: password
                    anchors.fill: parent
                    anchors.leftMargin: theme.spacingLg
                    anchors.rightMargin: reveal.width + theme.spacingSm
                    background: null
                    Accessible.name: "Senha"
                    Accessible.description: card.errorMessage
                    placeholderText: card.busy ? "Autenticando…" : "Senha"
                    placeholderTextColor: theme.textMedium
                    color: theme.textStrong
                    font.pixelSize: theme.fontSizeXl
                    readOnly: card.busy
                    echoMode: reveal.checked ? TextInput.Normal : TextInput.Password
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                    onAccepted: card.send()
                    onActiveFocusChanged: if (!activeFocus && !reveal.activeFocus) reveal.checked = false
                }
                ActionButton {
                    id: reveal
                    flatSurface: true
                    anchors.right: parent.right
                    anchors.rightMargin: theme.spacingSm
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40
                    height: 36
                    glyph: checked ? "" : ""
                    accessibleLabel: checked ? "Ocultar senha" : "Mostrar senha"
                    enabled: !card.busy
                    checkable: true
                    onClicked: card.focusPassword()
                }
            }

            Text {
                id: message
                width: parent.width
                height: Math.max(28, implicitHeight)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.Wrap
                color: "#FFE1CE"
                font.pixelSize: 16
                font.weight: Font.Medium
                textFormat: Text.PlainText
                text: card.errorMessage
                Accessible.role: Accessible.AlertMessage
                Accessible.name: text
            }

            Grid {
                width: parent.width
                columns: width < 280 ? 1 : 2
                spacing: theme.spacingMd
                ActionButton {
                    id: energyButton
                    width: parent.columns === 1 ? parent.width : 122
                    text: "Energia"
                    enabled: !card.busy
                    onClicked: {
                        card.clearSecret()
                        card.powerOpen = true
                        cancelButton.forceActiveFocus()
                    }
                }
                ActionButton {
                    width: parent.columns === 1 ? parent.width : parent.width - energyButton.width - parent.spacing
                    text: card.busy ? "Aguarde…" : (card.login ? "Entrar" : "Desbloquear")
                    bright: true
                    enabled: !card.busy
                    onClicked: card.send()
                }
            }
        }

        Column {
            id: power
            visible: card.powerOpen
            width: viewport.width
            y: Math.max(0, (viewport.height - implicitHeight) / 2)
            spacing: theme.spacingMd

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: card.selectedPower ? card.selectedPower.label + " o computador?" : "Energia"
                color: theme.textStrong
                font.pixelSize: theme.fontSizeTitle
                font.bold: true
            }
            Repeater {
                model: card.powerOptions
                ActionButton {
                    required property var modelData
                    required property int index
                    width: power.width
                    visible: !card.selectedPower
                    text: modelData.label
                    onClicked: {
                        card.powerIndex = index
                        cancelButton.forceActiveFocus()
                    }
                }
            }
            Text {
                visible: card.selectedPower !== null && card.selectedPower.command !== "suspend"
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: "Trabalhos não salvos podem ser perdidos."
                color: theme.textMedium
                font.pixelSize: theme.fontSizeLg
            }
            ActionButton {
                width: power.width
                visible: card.selectedPower !== null
                text: card.selectedPower?.label ?? ""
                onClicked: {
                    if (!card.selectedPower || card.busy) return
                    const action = card.selectedPower.command
                    card.closePower()
                    card.powerRequested(action)
                }
            }
            ActionButton {
                id: cancelButton
                width: power.width
                bright: true
                text: "Cancelar"
                onClicked: card.closePower()
            }
        }
    }

    component Picker: ComboBox {
        id: picker
        readonly property bool account: textRole === "displayName"
        enabled: !card.busy && count > 0
        height: 42
        leftPadding: theme.spacingMd
        rightPadding: 34
        font.pixelSize: account ? 19 : 16
        font.weight: account ? Font.DemiBold : Font.Medium
        indicator: Text {
            anchors.right: parent.right
            anchors.rightMargin: theme.spacingMd
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: 13
            font.family: theme.symbolFont
            color: theme.textMedium
            text: ""
        }
        background: Rectangle {
            radius: height / 2
            color: picker.hovered ? theme.hoverFill : (picker.account ? "transparent" : theme.itemFill)
            border.width: picker.activeFocus ? 2 : 1
            border.color: picker.activeFocus ? theme.focusColor : (picker.account ? "transparent" : theme.glassBorderStrong)
        }
        contentItem: Text {
            text: picker.displayText
            font: picker.font
            textFormat: Text.PlainText
            color: theme.textStrong
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
        delegate: ItemDelegate {
            id: choice
            required property var modelData
            required property int index
            width: picker.popup.width - 12
            height: 44
            highlighted: picker.highlightedIndex === index
            text: picker.account ? modelData.displayName + " (" + modelData.username + ")" : modelData.name
            contentItem: Text {
                text: choice.text
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: theme.textStrong
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle {
                color: choice.highlighted ? theme.activeFill : "transparent"
                radius: theme.radiusItem
            }
        }
        popup: Popup {
            y: picker.height + 4
            width: Math.min(form.width, Math.max(picker.width, 280))
            x: (picker.width - width) / 2
            margins: theme.islandMargin
            padding: 6
            height: Math.min(240, card.height - 16, picker.count * 44 + 12)
            background: Rectangle {
                color: theme.readingFill
                radius: theme.radiusCard
                border.color: theme.glassBorderStrong
            }
            contentItem: ListView {
                clip: true
                model: picker.delegateModel
                currentIndex: picker.highlightedIndex
                ScrollBar.vertical: ScrollBar {}
            }
        }
    }
}
