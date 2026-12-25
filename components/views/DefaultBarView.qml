import QtQuick
import ".."

Item {
    id: root
    property var toggleNotifications
    property var toggleSettings
    property bool compact: false
    readonly property int contentCollapsedWidth: Math.ceil(row.implicitWidth + 28)
    Theme { id: theme }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 10

        Clock {
            anchors.verticalCenter: parent.verticalCenter
            compact: root.compact
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 20
            color: theme.glassBorderStrong
        }
        Text {
            text: ""
            font.family: theme.symbolFont
            font.pixelSize: 15
            color: theme.textStrong
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: "Controles"
            visible: !root.compact
            font.pixelSize: 14
            font.weight: Font.DemiBold
            color: theme.textStrong
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    ActionButton {
        anchors.fill: parent
        accessibleLabel: "Abrir controles"
        flatSurface: true
        onClicked: root.toggleSettings()
        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: root.toggleNotifications()
        }
    }
}
