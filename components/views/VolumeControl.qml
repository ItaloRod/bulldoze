import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import ".."

RowLayout {
    id: root
    required property var audio
    property bool compact: false
    readonly property alias detailsButton: details
    signal detailsRequested()
    spacing: 8
    Theme { id: theme }

    ActionButton {
        glyph: root.audio?.icon ?? ""
        accessibleLabel: root.audio?.muted ? "Ativar som" : "Silenciar"
        flatSurface: true
        enabled: root.audio?.available ?? false
        onClicked: root.audio.toggleMute()
    }
    Text {
        visible: root.compact && root.width > 330
        text: "Som"
        color: theme.textStrong
        font.pixelSize: 16
        font.weight: Font.DemiBold
    }
    Slider {
        id: slider
        Accessible.name: "Volume"
        Layout.fillWidth: true
        Layout.minimumWidth: 50
        implicitHeight: 40
        enabled: root.audio?.available ?? false
        from: 0
        to: 100
        stepSize: 1
        value: Math.round((root.audio?.volumeRatio ?? 0) * 100)
        onMoved: root.audio.setVolume(value / 100)
        background: Rectangle {
            x: slider.leftPadding
            y: (slider.height - height) / 2
            width: slider.availableWidth
            height: 6
            radius: 3
            color: "#70FFFFFF"
            Rectangle {
                width: slider.visualPosition * parent.width
                height: parent.height
                radius: parent.radius
                color: theme.focusColor
            }
        }
        handle: Rectangle {
            x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
            y: (slider.height - height) / 2
            implicitWidth: 18
            implicitHeight: 18
            radius: 9
            color: theme.textStrong
            Rectangle {
                anchors.fill: parent
                anchors.margins: -5
                radius: height / 2
                color: "transparent"
                border.width: 2
                border.color: theme.focusColor
                visible: slider.visualFocus
            }
        }
    }
    Text {
        text: !root.audio?.available ? "Sem áudio" : root.audio.muted ? "Mudo" : root.audio.volume + "%"
        color: theme.textStrong
        font.pixelSize: 16
        font.weight: Font.DemiBold
    }
    ActionButton {
        id: details
        visible: root.compact
        glyph: ""
        accessibleLabel: "Escolher saída de som"
        flatSurface: true
        onClicked: root.detailsRequested()
    }
}
