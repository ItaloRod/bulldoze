import Quickshell
import QtQuick

Row {
    id: root

    property bool isExpanded: false
    property bool compact: false

    Theme {
        id: theme
    }

    spacing: 8

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter

        text: Qt.formatDateTime(clock.date, "HH:mm")
        color: theme.textStrong

        font.pixelSize: 13
        font.weight: Font.Medium
        renderType: Text.NativeRendering
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter

        text: {
            const str = clock.date.toLocaleDateString(Qt.locale("pt_BR"), "ddd, dd MMM")
            return str ? (str.charAt(0).toUpperCase() + str.slice(1)) : ""
        }
        color: root.isExpanded ? theme.textMedium : theme.textMuted

        font.pixelSize: 12
        visible: !root.compact
        font.weight: Font.Medium
        renderType: Text.NativeRendering
    }
}

