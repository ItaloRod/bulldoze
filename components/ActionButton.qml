import QtQuick
import QtQuick.Controls.Basic

Button {
    id: control
    property string glyph: ""
    property string accessibleLabel: text
    property bool selected: false
    property bool outlined: false
    property bool bright: false
    property bool flatSurface: false
    property real corner: height / 2
    readonly property color foreground: bright ? theme.ink : theme.textStrong
    Theme { id: theme }

    implicitWidth: Math.max(theme.minTarget, contentItem.implicitWidth + (text ? 32 : 12))
    implicitHeight: Math.max(40, contentItem.implicitHeight + 12)
    padding: 0
    opacity: enabled ? 1 : 0.65
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: accessibleLabel
    Accessible.role: Accessible.Button
    Accessible.onPressAction: click()
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()

    background: Rectangle {
        radius: control.corner
        color: control.bright ? (control.down ? "#76C7B4" : theme.focusColor)
              : control.down ? theme.activeFill
              : control.hovered ? theme.hoverFill : control.flatSurface ? "transparent" : theme.itemFill
        border.width: control.visualFocus || control.selected ? 2 : 1
        border.color: control.visualFocus ? (control.bright ? theme.ink : theme.focusColor)
                    : control.selected ? theme.focusColor
                    : control.outlined ? theme.glassBorderStrong : control.flatSurface ? "transparent" : theme.glassBorder
        Rectangle {
            anchors.fill: parent
            anchors.margins: 3
            visible: control.visualFocus && control.selected
            radius: Math.max(0, control.corner - 3)
            color: "transparent"
            border.color: control.foreground
        }
    }
    contentItem: Item {
        id: contents
        implicitWidth: iconLabel.implicitWidth + caption.implicitWidth + labels.spacing
        implicitHeight: Math.max(iconLabel.implicitHeight, caption.implicitHeight)
        Row {
            id: labels
            anchors.centerIn: parent
            spacing: control.glyph && control.text ? 9 : 0
            Text {
                id: iconLabel
                anchors.verticalCenter: parent.verticalCenter
                font.family: theme.symbolFont
                font.pixelSize: 16
                text: control.glyph
                color: control.foreground
            }
            Text {
                id: caption
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: 14
                font.weight: Font.DemiBold
                text: control.text
                textFormat: Text.PlainText
                color: control.foreground
                width: Math.max(0, Math.min(implicitWidth, control.width - iconLabel.width - labels.spacing - 10))
                elide: Text.ElideRight
            }
        }
    }
}
