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
