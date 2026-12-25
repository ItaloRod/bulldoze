pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland

ListView {
    id: root
    property var activateWorkspace
    readonly property int cellWidth: 40
    readonly property var workspaceList: Hyprland.workspaces.values.filter(ws => ws && ws.id > 0).sort((a, b) => a.id - b.id)
    readonly property int activeId: Hyprland.focusedWorkspace?.id ?? -1
    implicitWidth: count * cellWidth
    implicitHeight: 36
    orientation: ListView.Horizontal
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: workspaceList
    currentIndex: workspaceList.findIndex(ws => ws.id === activeId)
    highlightMoveDuration: 0
    onCurrentIndexChanged: revealActive()
    onWidthChanged: revealActive()
    function revealActive() {
        if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
    }

    delegate: Item {
        required property var modelData
        readonly property bool active: root.activeId === modelData.id
        width: root.cellWidth
        height: root.height
        ActionButton {
            anchors.centerIn: parent
            width: 36
            height: 36
            text: String(parent.modelData.id)
            accessibleLabel: "Área " + text + (parent.active ? ", ativa" : "")
            bright: parent.active
            flatSurface: true
            onClicked: root.activateWorkspace(parent.modelData.id)
        }
    }
}
