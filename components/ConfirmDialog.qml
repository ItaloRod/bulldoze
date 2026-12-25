import QtQuick

FocusScope {
    id: root
    property bool open: false
    property bool reduceMotion: false
    property string title: "Confirmação"
    property string description: "Deseja realmente prosseguir?"
    property string icon: ""
    property var onConfirm
    property var onCancel
    Theme { id: theme }
    visible: open
    focus: open
    Keys.onEscapePressed: root.onCancel()
    onOpenChanged: if (open) cancel.forceActiveFocus(Qt.TabFocusReason)

    MouseArea {
        anchors.fill: parent
        onClicked: root.onCancel()
    }
    LiquidGlass {
        anchors.centerIn: parent
        width: Math.min(420, parent.width - 16)
        height: content.implicitHeight + 40
        radius: theme.radiusModal
        reading: true
        scale: root.open ? 1 : 0.96
        Behavior on scale {
            enabled: !root.reduceMotion
            NumberAnimation { duration: theme.animDurationMicro }
        }
        MouseArea { anchors.fill: parent }
        Column {
            id: content
            anchors.centerIn: parent
            width: parent.width - 40
            spacing: 18
            Text {
                text: root.icon + "   " + root.title
                width: parent.width
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                font.pixelSize: 20
                font.weight: Font.Bold
                color: theme.textStrong
            }
            Text {
                width: parent.width
                text: root.description
                textFormat: Text.PlainText
                font.pixelSize: 16
                color: theme.textMedium
                wrapMode: Text.Wrap
            }
            Flow {
                width: parent.width
                spacing: 8
                ActionButton {
                    id: cancel
                    text: "Cancelar"
                    width: Math.max(110, (parent.width - 8) / 2)
                    onClicked: root.onCancel()
                }
                ActionButton {
                    text: "Confirmar"
                    width: Math.max(110, (parent.width - 8) / 2)
                    onClicked: root.onConfirm()
                }
            }
        }
    }
}
