pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "."

FocusScope {
    id: root

    property bool open: false
    property bool reduceMotion: false
    signal closeRequested()
    readonly property alias dialogBox: dialogBox

    visible: open
    focus: open
    Keys.onEscapePressed: root.closeRequested()

    Theme { id: theme }

    // A escolha por botão e os atalhos editam o mesmo texto.
    readonly property string rawQuery: searchInput.text.trim()
    readonly property bool isCommandMode: rawQuery.startsWith(">")
    readonly property string commandText: isCommandMode ? rawQuery.slice(1).trim() : ""
    readonly property bool isWebSearchMode: rawQuery.startsWith("/")
    readonly property string webSearchText: isWebSearchMode ? rawQuery.slice(1).trim() : ""
    readonly property bool isAllAppsMode: rawQuery === "*"
    readonly property bool localMode: !isCommandMode && !isWebSearchMode
    readonly property string terminal: Quickshell.env("TERMINAL") || "kitty"
    readonly property string actionText: isCommandMode ? "Executar" : isWebSearchMode ? "Pesquisar" : "Abrir"
    readonly property string hint: isCommandMode ? "Digite um comando" : isWebSearchMode ? "Pesquisar no Firefox" : "Buscar aplicativos"

    function chooseMode(prefix: string) {
        const value = isCommandMode ? commandText : isWebSearchMode ? webSearchText : isAllAppsMode ? "" : rawQuery
        searchInput.text = prefix === "*" ? "*" : prefix + value
        searchInput.forceActiveFocus()
        searchInput.cursorPosition = searchInput.text.length
        if (prefix === "*") searchInput.selectAll()
    }

    function normalizeName(name: string): string {
        return name.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
    }

    readonly property var filteredApps: {
        if (!open || !localMode || !rawQuery) return []
        const apps = DesktopEntries.applications.values
        const query = normalizeName(rawQuery)
        const matches = []
        for (const app of apps) {
            if (!app || app.noDisplay) continue
            const name = normalizeName(app.name || "")
            if (!isAllAppsMode && !name.includes(query) && !normalizeName(app.genericName || "").includes(query)) continue
            const rank = name === query ? 0 : name.startsWith(query) ? 1 : 2
            matches.push({ app, name, rank })
        }
        matches.sort((a, b) => {
            if (!root.isAllAppsMode) {
                if (a.rank !== b.rank) return a.rank - b.rank
                if (a.name.length !== b.name.length) return a.name.length - b.name.length
            }
            return a.name.localeCompare(b.name)
        })
        return matches.map(entry => entry.app)
    }
    readonly property var results: {
        if (localMode) return filteredApps
        const value = isCommandMode ? commandText : webSearchText
        return value ? [value] : []
    }
    readonly property int resultCount: results.length
    readonly property bool hasExpandedView: resultCount > 0
    readonly property bool noMatches: localMode && !!rawQuery && !hasExpandedView

    function selectResult(index: int) {
        if (!resultCount) return
        resultsList.currentIndex = Math.max(0, Math.min(index, resultCount - 1))
        resultsList.positionViewAtIndex(resultsList.currentIndex, ListView.Contain)
    }

    function activate(index: int) {
        if (!open || index < 0 || index >= resultCount) return
        if (isCommandMode) {
            if (commandText) Quickshell.execDetached([terminal, "--hold", "sh", "-c", commandText])
        } else if (isWebSearchMode) {
            if (/^https?:\/\//i.test(webSearchText)) Quickshell.execDetached(["firefox", webSearchText])
            else if (webSearchText) Quickshell.execDetached(["firefox", "--search", webSearchText])
        } else {
            filteredApps[index].execute()
        }
        root.closeRequested()
    }

    onOpenChanged: {
        if (open) {
            searchInput.clear()
            Qt.callLater(() => { if (root.open && root.visible) searchInput.forceActiveFocus() })
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.closeRequested()
    }

    Item {
        id: dialogBox
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: theme.islandMargin
        width: Math.max(0, Math.min(root.width - 2 * theme.islandMargin, root.hasExpandedView ? 560 : 486))
        height: Math.max(0, Math.min(root.height - 2 * theme.islandMargin, content.implicitHeight + 2 * inset))
        readonly property int inset: width < 420 || root.height < 300 ? theme.spacingMd : theme.spacingXl

        Behavior on height {
            enabled: !root.reduceMotion && root.open
            NumberAnimation { duration: theme.animDurationFast; easing.type: Easing.OutCubic }
        }

        LiquidGlass {
            anchors.fill: parent
            radius: theme.radiusIsland
            fillColor: theme.readingFill
        }

        MouseArea {
            anchors.fill: parent
            onClicked: searchInput.forceActiveFocus()
        }

        Column {
            id: content
            anchors.fill: parent
            anchors.margins: dialogBox.inset
            spacing: theme.spacingMd
            clip: true

            Rectangle {
                width: parent.width
                height: Math.max(52, searchInput.implicitHeight + 8)
                radius: height / 2
                color: theme.itemFill
                border.width: searchInput.activeFocus && !root.resultCount ? 2 : 1
                border.color: searchInput.activeFocus ? theme.focusColor : theme.glassBorderStrong

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: theme.spacingLg
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.isCommandMode ? "" : root.isWebSearchMode ? "" : root.isAllAppsMode ? "" : ""
                    font.family: theme.symbolFont
                    color: theme.textStrong
                    font.pixelSize: theme.fontSizeXl
                    Accessible.ignored: true
                }

                TextField {
                    id: searchInput
                    anchors.left: parent.left
                    anchors.leftMargin: 48
                    anchors.right: clearButton.left
                    anchors.verticalCenter: parent.verticalCenter
                    background: null
                    color: theme.textStrong
                    placeholderText: root.hint
                    placeholderTextColor: theme.textMedium
                    selectionColor: theme.focusColor
                    selectedTextColor: theme.ink
                    font.pixelSize: theme.fontSizeXl
                    Accessible.name: root.hint
                    Accessible.description: (resultsList.currentItem as Button)?.text ?? ""
                    clip: true
                    onTextChanged: root.selectResult(0)
                    Keys.onDownPressed: root.selectResult(resultsList.currentIndex + 1)
                    Keys.onUpPressed: root.selectResult(resultsList.currentIndex - 1)
                    onAccepted: root.activate(resultsList.currentIndex)
                }

                ActionButton {
                    id: clearButton
                    anchors.right: parent.right
                    anchors.rightMargin: theme.spacingSm
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !!searchInput.text
                    width: 36
                    height: width
                    glyph: ""
                    accessibleLabel: "Limpar busca"
                    onClicked: {
                        searchInput.clear()
                        searchInput.forceActiveFocus()
                    }
                }
            }

            RowLayout {
                width: parent.width
                visible: !root.hasExpandedView && !root.noMatches
                spacing: theme.spacingSm

                Repeater {
                    model: [
                        { label: "Aplicativos", prefix: "" },
                        { label: "Web", prefix: "/ " },
                        { label: "Comandos", prefix: "> " }
                    ]
                    ActionButton {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        Layout.minimumWidth: theme.minTarget
                        text: modelData.label
                        bright: index === (root.localMode ? 0 : root.isWebSearchMode ? 1 : 2)
                        Accessible.checkable: true
                        Accessible.checked: bright
                        onClicked: root.chooseMode(modelData.prefix)
                    }
                }
            }

            Text {
                width: parent.width
                visible: root.noMatches || (!root.hasExpandedView && !root.localMode)
                wrapMode: Text.Wrap
                color: theme.textMedium
                font.pixelSize: theme.fontSizeLg
                textFormat: Text.PlainText
                text: root.noMatches
                    ? (root.isAllAppsMode ? "Nenhum aplicativo disponível" : "Nenhum aplicativo encontrado. Confira a grafia.")
                    : root.isWebSearchMode ? root.hint : root.hint + " para " + root.terminal
            }

            ActionButton {
                width: parent.width
                visible: !root.hasExpandedView && root.localMode && !root.isAllAppsMode
                text: root.noMatches ? "Ver todos os aplicativos" : "Todos os aplicativos"
                onClicked: root.chooseMode("*")
            }

            ListView {
                id: resultsList
                width: parent.width
                visible: root.hasExpandedView
                readonly property int rowHeight: Math.max(68, primaryMetrics.height + secondaryMetrics.height + theme.spacingXl)
                height: Math.max(0, Math.min(count * rowHeight, 5 * rowHeight, root.height - 2 * theme.islandMargin
                        - 2 * dialogBox.inset - searchInput.parent.height - navigationHints.height - 2 * content.spacing))
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                keyNavigationEnabled: true
                activeFocusOnTab: true
                highlightMoveDuration: root.reduceMotion ? 0 : theme.animDurationMicro
                model: root.results
                onCountChanged: root.selectResult(Math.max(0, currentIndex))
                Keys.onReturnPressed: root.activate(currentIndex)
                Keys.onEnterPressed: root.activate(currentIndex)
                Keys.onSpacePressed: root.activate(currentIndex)
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                FontMetrics { id: primaryMetrics; font.pixelSize: theme.fontSizeXl }
                FontMetrics { id: secondaryMetrics; font.pixelSize: theme.fontSizeLg }

                delegate: Button {
                    id: resultRow
                    required property var modelData
                    required property int index
                    readonly property bool current: ListView.isCurrentItem
                    readonly property string title: root.localMode ? (modelData.name || "") : String(modelData)
                    readonly property string detail: root.isCommandMode ? "Terminal · " + root.terminal
                        : root.isWebSearchMode ? "Firefox" : (modelData.genericName || modelData.comment || "Aplicativo")
                    width: resultsList.width
                    height: resultsList.rowHeight
                    padding: theme.spacingMd
                    focusPolicy: Qt.NoFocus
                    text: root.actionText + " " + title + ", " + detail
                    Accessible.name: text
                    Accessible.selected: current
                    onClicked: root.activate(index)
                    background: Rectangle {
                        radius: theme.radiusCard
                        color: resultRow.current || resultRow.hovered ? theme.hoverFill : "transparent"
                        border.width: resultRow.current ? 2 : 0
                        border.color: theme.focusColor
                    }
                    contentItem: RowLayout {
                        spacing: theme.spacingMd
                        Rectangle {
                            visible: resultRow.width >= 360
                            implicitWidth: 40
                            implicitHeight: 40
                            radius: 20
                            color: theme.activeFill

                            Text {
                                anchors.centerIn: parent
                                visible: appIcon.status !== Image.Ready
                                text: root.isCommandMode ? "" : root.isWebSearchMode ? "" : ""
                                font.family: theme.symbolFont
                                color: theme.textStrong
                                font.pixelSize: theme.fontSizeTitle
                                Accessible.ignored: true
                            }
                            IconImage {
                                id: appIcon
                                anchors.fill: parent
                                anchors.margins: theme.spacingXs
                                source: {
                                    const icon = root.localMode ? resultRow.modelData.icon : root.isWebSearchMode ? "firefox" : ""
                                    if (!icon) return ""
                                    if (icon.startsWith("/")) return "file://" + icon
                                    if (icon.startsWith("file://") || icon.startsWith("image://")) return icon
                                    return Quickshell.hasThemeIcon(icon) ? Quickshell.iconPath(icon) : ""
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: theme.spacingXs
                            Text {
                                Layout.fillWidth: true
                                text: resultRow.title
                                textFormat: Text.PlainText
                                font.pixelSize: primaryMetrics.font.pixelSize
                                font.weight: Font.DemiBold
                                color: theme.textStrong
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: resultRow.detail
                                textFormat: Text.PlainText
                                font: secondaryMetrics.font
                                color: theme.textMedium
                                elide: Text.ElideRight
                            }
                        }
                        Rectangle {
                            visible: resultRow.current
                            color: theme.focusColor
                            implicitWidth: Math.max(88, actionLabel.implicitWidth + theme.spacingXl)
                            implicitHeight: Math.max(theme.minTarget, actionLabel.implicitHeight + theme.spacingSm)
                            radius: height / 2
                            Text {
                                id: actionLabel
                                anchors.centerIn: parent
                                text: root.actionText
                                color: theme.ink
                                font.pixelSize: theme.fontSizeLg
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }
            }

            RowLayout {
                id: navigationHints
                width: parent.width
                visible: root.hasExpandedView && root.height > 300 && width > 350
                height: visible ? implicitHeight + theme.spacingXs : 0
                Repeater {
                    model: ["↑ ↓  Selecionar", "Enter  " + root.actionText, "Esc  Fechar"]
                    Text {
                        required property int index
                        required property string modelData
                        Layout.fillWidth: true
                        horizontalAlignment: index === 0 ? Text.AlignLeft : index === 1 ? Text.AlignHCenter : Text.AlignRight
                        text: modelData
                        color: theme.textMedium
                        font.pixelSize: theme.fontSizeLg
                    }
                }
            }
        }
    }
}
