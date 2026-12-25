pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import "components"
import "components/views"
import "modules"

ShellRoot {
    id: shell

    // Only one modal owns keyboard focus, on the monitor that opened it.
    property string activeMode: "none"
    property string panelScreen: ""
    property string activeLauncherTab: "home"
    property alias activeSettingsTab: shell.activeLauncherTab
    property bool isFullscreenActive: false
    readonly property bool isLauncherOpen: activeMode === "launcher"
    readonly property bool isSpotlightOpen: activeMode === "search"
    readonly property bool isNotifOpen: activeMode === "notifications"
    readonly property bool isChatOpen: activeMode === "chat"
    readonly property bool isConfirmOpen: activeMode === "confirm"
    readonly property bool isTrayOpen: activeMode === "tray"

    function present(mode, screenName) {
        if (isConfirmOpen) return
        closeWorkspaceBar()
        audioBarTimer.stop()
        isAudioBarOpen = false
        panelScreen = screenName || Hyprland.focusedMonitor?.name || Quickshell.screens[0]?.name || ""
        activeMode = mode
    }

    function dismiss(mode) {
        if (activeMode === mode) activeMode = "none"
    }

    onIsFullscreenActiveChanged: {
        if (isFullscreenActive) {
            closeWorkspaceBar()
            closeTrayBar()
            isAudioBarOpen = false
        }
    }

    property string confirmTitle: ""
    property string confirmDesc: ""
    property string confirmAction: ""
    property string confirmIcon: ""

    Process {
        id: confirmActionProc
    }

    Process {
        id: hyprEventsProc
        command: [decodeURIComponent(Qt.resolvedUrl("scripts/bulldoze-hypr-events.py").toString().replace("file://", ""))]
        running: true
        stdout: SplitParser {
            onRead: data => {
                const line = data.trim()
                if (line.startsWith("FULLSCREEN:")) {
                    shell.isFullscreenActive = line.endsWith(":1")
                }
            }
        }
    }

    Appearance {
        id: globalAppearance
    }

    Theme {
        id: desktopTheme
    }

    Network {
        id: globalNetwork
    }

    Bluetooth {
        id: globalBluetooth
    }

    Gaming {
        id: globalGaming
    }

    UserProfile {
        id: globalUserProfile
    }

    WallpaperEngine {
        id: globalWallpaper
        optimizerActive: globalGaming.bulldoptimizerEnabled && globalGaming.boWallpaperStatic
    }

    Notifications {
        id: globalNotifications
        property bool ready: false

        Component.onCompleted: {
            readyTimer.start()
        }

        property var readyTimer: Timer {
            interval: 1000
            onTriggered: globalNotifications.ready = true
        }
    }

    Audio {
        id: globalAudio
        property bool ready: false

        onVolumeChanged: {
            if (ready && !(shell.isLauncherOpen && ["home", "sound"].includes(shell.activeLauncherTab))) {
                shell.showAudioBar()
            }
        }

        onMutedChanged: {
            if (ready && !(shell.isLauncherOpen && ["home", "sound"].includes(shell.activeLauncherTab))) {
                shell.showAudioBar()
            }
        }

        Component.onCompleted: {
            readyTimer.start()
        }

        property var readyTimer: Timer {
            interval: 1000
            onTriggered: globalAudio.ready = true
        }
    }

    property bool isAudioBarOpen: false

    property var audioBarTimer: Timer {
        interval: 2000
        repeat: false
        onTriggered: {
            shell.isAudioBarOpen = false
        }
    }

    property bool wsReady: false
    property var currentFocusedWorkspace: Hyprland.focusedWorkspace
    onCurrentFocusedWorkspaceChanged: {
        if (shell.wsReady) {
            shell.showWorkspaceBar(2000)
        }
    }

    property var wsReadyTimer: Timer {
        id: wsReadyTimer
        interval: 1000
        running: true
        onTriggered: shell.wsReady = true
    }

    property bool isWorkspaceOpen: false

    property var workspaceBarTimer: Timer {
        interval: 2000
        repeat: false
        onTriggered: {
            shell.isWorkspaceOpen = false
        }
    }

    property bool isTrayMenuOpen: false
    function showTrayBar(screenName) {
        present("tray", screenName)
    }
    function closeTrayBar() { dismiss("tray") }
    function toggleTrayBar() {
        if (isTrayOpen) closeTrayBar()
        else showTrayBar()
    }

    function showAudioBar() {
        if (shell.isFullscreenActive) return
        if (shell.isLauncherOpen && ["home", "sound"].includes(shell.activeLauncherTab)) return
        shell.isAudioBarOpen = true
        audioBarTimer.restart()
    }

    function toggleAudioBar() {
        if (shell.isAudioBarOpen) {
            shell.isAudioBarOpen = false
            audioBarTimer.stop()
        } else {
            shell.isAudioBarOpen = true
            audioBarTimer.restart()
        }
    }

    function showWorkspaceBar(timeout) {
        if (shell.isFullscreenActive) return
        if (isSpotlightOpen) closeSpotlight()
        if (activeMode !== "none") return
        shell.isWorkspaceOpen = true
        if (timeout > 0) {
            workspaceBarTimer.interval = timeout
            workspaceBarTimer.restart()
        } else {
            workspaceBarTimer.stop()
        }
    }

    function closeWorkspaceBar() {
        workspaceBarTimer.stop()
        shell.isWorkspaceOpen = false
    }

    function toggleLauncher(screenName) {
        if (isLauncherOpen) closeLauncher()
        else openLauncherTab("home", screenName)
    }

    function openLauncherTab(tab, screenName) {
        if (isConfirmOpen) return
        activeLauncherTab = tab || "home"
        present("launcher", screenName)
    }

    function openSettingsTab(tab) { openLauncherTab(tab) }
    function closeLauncher() { dismiss("launcher") }
    function toggleChat(screenName) {
        if (isChatOpen) closeChat()
        else present("chat", screenName)
    }
    function closeChat() { dismiss("chat") }
    function toggleSpotlight() {
        if (isSpotlightOpen) closeSpotlight()
        else openSpotlight()
    }
    function openSpotlight(screenName) { present("search", screenName) }
    function closeSpotlight() { dismiss("search") }
    function toggleNotifications(screenName) {
        if (isNotifOpen) closeNotification()
        else openNotifications(screenName)
    }
    function openNotifications(screenName) { present("notifications", screenName) }
    function closeNotification() { dismiss("notifications") }

    function activateWorkspace(id) {
        if (shell.isLauncherOpen) shell.closeLauncher()
        for (const workspace of Hyprland.workspaces.values) {
            if (workspace.id === id) {
                workspace.activate()
                return
            }
        }
    }

    function lockScreen() {
        shell.cancelConfirm()
        shell.activeMode = "none"
        shell.closeWorkspaceBar()
        globalLockScreen.lock()
    }

    function requestConfirm(title, desc, action, icon) {
        if (isConfirmOpen) return
        present("confirm", isLauncherOpen ? panelScreen : "")
        shell.confirmTitle = title || "Confirmação"
        shell.confirmDesc = desc || "Deseja realmente prosseguir?"
        shell.confirmAction = action || ""
        shell.confirmIcon = icon || ""
    }

    function cancelConfirm() {
        dismiss("confirm")
        shell.confirmAction = ""
    }

    function acceptConfirm() {
        const act = shell.confirmAction
        dismiss("confirm")
        shell.confirmAction = ""
        if (act) {
            confirmActionProc.exec(["sh", "-c", act])
        }
    }

    IpcHandler {
        target: "shell"
        function toggleLauncher() { shell.toggleLauncher() }
        function toggleSearch() { shell.toggleSpotlight() }
        function toggleSpotlight() { shell.toggleSpotlight() }
        function openSpotlight() { shell.openSpotlight() }
        function closeSpotlight() { shell.closeSpotlight() }
        function toggleChat() { shell.toggleChat() }
        function toggleWorkspaces() { if (shell.isWorkspaceOpen) shell.closeWorkspaceBar(); else shell.showWorkspaceBar(2000) }
        function showWorkspaces() { shell.showWorkspaceBar(2000) }
        function toggleAudio() { shell.toggleAudioBar() }
        function toggleGaming() { shell.openLauncherTab("gaming") }
        function toggleGamingSettings() { shell.openLauncherTab("gaming") }
        function toggleSettings() { shell.toggleLauncher() }
        function toggleTray() { shell.toggleTrayBar() }
        function showTray() { shell.showTrayBar() }
        function closeTray() { shell.closeTrayBar() }
        function toggleLauncherBar() { shell.toggleLauncher() }
        function openSettings(tab: string) { shell.openLauncherTab(tab) }
        function openLauncher(tab: string) { shell.openLauncherTab(tab) }
        function toggleWallpaper() { shell.openLauncherTab("wallpaper") }
        function toggleWallpaperModal() { shell.openLauncherTab("wallpaper") }
        function toggleProfile() { shell.openLauncherTab("profile") }
        function togglePowerMenu() { shell.openLauncherTab("power") }
        function toggleNotifications() { shell.toggleNotifications() }
        function expandNotifications() { shell.openNotifications() }
        function toggleControlCenter() { shell.openLauncherTab("home") }
        function closeActiveMode() { shell.closeLauncher() }
        function closeLauncher() { shell.closeLauncher() }
        function lockScreen() { shell.lockScreen() }
        function requestConfirm(title: string, desc: string, action: string, icon: string) { shell.requestConfirm(title, desc, action, icon) }
        function cancelConfirm() { shell.cancelConfirm() }
        function raiseVolume() { globalAudio.stepVolume(0.05); shell.showAudioBar() }
        function lowerVolume() { globalAudio.stepVolume(-0.05); shell.showAudioBar() }
        function toggleMute() { globalAudio.toggleMute(); shell.showAudioBar() }
        function reloadWallpaperSnapshot() { globalWallpaper.snapshotVersion++ }
    }

    // Static Desktop Wallpaper for GameMode (Zero-GPU Mode)
    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                required property var modelData
                screen: modelData

                WlrLayershell.namespace: "bulldoze-wallpaper-static"
                WlrLayershell.layer: WlrLayer.Background
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusiveZone: -1
                focusable: false
                visible: globalGaming.bulldoptimizerEnabled && globalGaming.boWallpaperStatic

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }

                color: "transparent"

                Image {
                    id: staticWallpaperImg
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    source: "file://" + Quickshell.env("HOME") + "/.cache/bulldoze/Wallpaper_greeter.png"
                    asynchronous: true
                    cache: false
                    onStatusChanged: {
                        if (status === Image.Error) {
                            source = "file:///var/lib/greetd/Wallpaper_greeter.png"
                        }
                    }

                    Connections {
                        target: globalWallpaper
                        function onSnapshotVersionChanged() {
                            staticWallpaperImg.source = ""
                            staticWallpaperImg.source = "file://" + Quickshell.env("HOME") + "/.cache/bulldoze/Wallpaper_greeter.png"
                        }
                    }
                }
            }
        }
    }

    // Main Bulldoze Shell Window: Dynamic Island, Tray, Launcher, Spotlight, Notifications, Audio, Workspaces & Confirm Dialog
    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: root
                required property var modelData
                screen: modelData

                WlrLayershell.namespace: "bulldoze-bar"
                readonly property bool ownsPanel: shell.activeMode !== "none" && (modelData.name === shell.panelScreen ||
                    (!Quickshell.screens.some(s => s.name === shell.panelScreen) && screen === Quickshell.screens[0]))
                readonly property bool isLauncherOpen: ownsPanel && shell.isLauncherOpen
                readonly property bool isChatOpen: ownsPanel && shell.isChatOpen
                readonly property bool isConfirmOpen: ownsPanel && shell.isConfirmOpen
                readonly property bool isSpotlightOpen: ownsPanel && shell.isSpotlightOpen
                readonly property bool isNotifOpen: ownsPanel && shell.isNotifOpen
                readonly property bool isTrayOpen: ownsPanel && shell.isTrayOpen
                readonly property bool reduced: globalAppearance.reduceMotion
                WlrLayershell.layer: ownsPanel ? WlrLayer.Overlay : WlrLayer.Top
                WlrLayershell.keyboardFocus: ownsPanel ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
                exclusiveZone: -1
                focusable: ownsPanel
                visible: !shell.isFullscreenActive || ownsPanel
                color: "transparent"

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }

                mask: Region {
                    item: root.ownsPanel ? mainContainer : null
                    Region { item: searchPill.visible ? searchPill : null }
                    Region { item: notchContainer.visible ? notchContainer : null }
                    Region { item: topTrayContainer.visible ? topTrayContainer : null }
                    Region { item: shell.isAudioBarOpen ? leftAudioBarContainer : null }
                    Region { item: notifCenter.visible && notifCenter.toastVisible ? notifCenter.toastContainer : null }
                    Region {
                        item: shell.isWorkspaceOpen || root.isChatOpen ? bottomLauncherContainer
                              : workspaceBottomTrigger.visible ? workspaceBottomTrigger : null
                    }
                }

                HyprlandFocusGrab {
                    windows: [root]
                    active: root.ownsPanel && !topTrayView.isAnyMenuOpen
                    onCleared: {
                        if (!root.ownsPanel || topTrayView.isAnyMenuOpen) return
                        if (root.isConfirmOpen) shell.cancelConfirm()
                        else shell.activeMode = "none"
                    }
                }


                // Dynamic Island Top Bar Geometry & Animation (Collapsed vs Expanded Launcher)
                property int collapsedWidth: (defaultBarView && defaultBarView.contentCollapsedWidth > 0) ? defaultBarView.contentCollapsedWidth : 170
                property real targetNotchWidth: root.isLauncherOpen ? Math.max(0, Math.min(width - 2 * desktopTheme.islandMargin, Math.max(500, Math.round(width * 0.33)))) : collapsedWidth
                property real targetNotchHeight: root.isLauncherOpen ? Math.max(0, Math.min(height - 2 * desktopTheme.islandMargin, Math.max(460, Math.round(height * 0.50)))) : desktopTheme.notchHeight

                property real animNotchWidth: targetNotchWidth
                property real animNotchHeight: targetNotchHeight

                Behavior on animNotchWidth {
                    enabled: !root.reduced
                    NumberAnimation {
                        duration: root.isLauncherOpen ? 320 : desktopTheme.animDurationFast
                        easing.type: root.isLauncherOpen ? Easing.OutBack : Easing.OutCubic
                        easing.overshoot: root.isLauncherOpen ? 1.06 : 1.15
                    }
                }

                Behavior on animNotchHeight {
                    enabled: !root.reduced
                    NumberAnimation {
                        duration: root.isLauncherOpen ? 320 : desktopTheme.animDurationFast
                        easing.type: root.isLauncherOpen ? Easing.OutBack : Easing.OutCubic
                        easing.overshoot: root.isLauncherOpen ? 1.06 : 1.15
                    }
                }

                readonly property real notchLeft: Math.round((root.width - animNotchWidth) / 2)
                readonly property real notchRight: notchLeft + animNotchWidth

                // System Tray Panel geometry (top-right corner floating pill)
                readonly property int trayHeight: desktopTheme.notchHeight
                property int trayTargetWidth: (topTrayView && topTrayView.idealWidth > 0) ? topTrayView.idealWidth : 48
                property real targetTrayWidth: trayTargetWidth
                property real targetTrayHeight: trayHeight

                property real animTrayWidth: targetTrayWidth
                property real animTrayHeight: targetTrayHeight

                Behavior on animTrayWidth {
                    enabled: !root.reduced
                    NumberAnimation {
                        duration: desktopTheme.animDurationFast
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.05
                    }
                }

                Behavior on animTrayHeight {
                    enabled: !root.reduced
                    NumberAnimation {
                        duration: desktopTheme.animDurationFast
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.05
                    }
                }

                readonly property real trayRight: root.width - desktopTheme.islandMargin
                readonly property real trayLeft: trayRight - animTrayWidth
                readonly property real trayTop: desktopTheme.islandMargin
                readonly property real trayBottom: trayTop + animTrayHeight

                // Left Audio Bar Morphing Properties
                property int audioTargetWidth: shell.isAudioBarOpen ? 48 : 0
                property int audioTargetHeight: shell.isAudioBarOpen ? 230 : 0
                property real animAudioWidth: audioTargetWidth
                property real animAudioHeight: audioTargetHeight

                Behavior on animAudioWidth {
                    enabled: !root.reduced
                    NumberAnimation {
                        duration: shell.isAudioBarOpen ? desktopTheme.animDurationSlow : desktopTheme.animDurationExit
                        easing.type: shell.isAudioBarOpen ? Easing.OutBack : Easing.InQuad
                        easing.overshoot: 1.15
                    }
                }

                Behavior on animAudioHeight {
                    enabled: !root.reduced
                    NumberAnimation {
                        duration: shell.isAudioBarOpen ? desktopTheme.animDurationSlow : desktopTheme.animDurationExit
                        easing.type: shell.isAudioBarOpen ? Easing.OutBack : Easing.InQuad
                    }
                }

                readonly property real audioLeft: desktopTheme.islandMargin
                readonly property real audioTop: Math.round((root.height - animAudioHeight) / 2)

                // Bottom Workspace Dock
                readonly property real concaveWidth: desktopTheme.notchConcaveWidth
                readonly property real concaveHeight: desktopTheme.notchConcaveHeight
                readonly property real bottomRadius: desktopTheme.notchBottomRadius
                readonly property real topRadius: 18

                readonly property int workspacePillsWidth: bottomWorkspacePills.implicitWidth
                readonly property int workspaceTargetWidth: Math.min(root.width - 16, workspacePillsWidth + 126)
                property int launcherTargetHeight: root.isChatOpen ? Math.min(480, root.height - 16) : (shell.isWorkspaceOpen ? 48 : 0)
                property int launcherTargetWidth: root.isChatOpen ? Math.min(640, root.width - 16) : root.workspaceTargetWidth
                property real animLauncherHeight: launcherTargetHeight
                property real animLauncherWidth: launcherTargetWidth

                Behavior on animLauncherHeight {
                    enabled: !root.reduced
                    NumberAnimation {
                        duration: root.isChatOpen ? 320 : (shell.isWorkspaceOpen ? desktopTheme.animDurationNormal : desktopTheme.animDurationExit)
                        easing.type: (root.isChatOpen || shell.isWorkspaceOpen) ? Easing.OutBack : Easing.InQuad
                        easing.overshoot: root.isChatOpen ? 1.05 : 1.15
                    }
                }

                Behavior on animLauncherWidth {
                    enabled: !root.reduced
                    NumberAnimation {
                        duration: root.isChatOpen ? 320 : (shell.isWorkspaceOpen ? desktopTheme.animDurationNormal : desktopTheme.animDurationExit)
                        easing.type: (root.isChatOpen || shell.isWorkspaceOpen) ? Easing.OutBack : Easing.InQuad
                        easing.overshoot: root.isChatOpen ? 1.05 : 1.15
                    }
                }

                readonly property real launcherLeft: Math.round((root.width - animLauncherWidth) / 2)
                readonly property real launcherRight: launcherLeft + animLauncherWidth
                readonly property real launcherTop: root.height - desktopTheme.islandMargin - animLauncherHeight

                Item {
                    id: mainContainer
                    anchors.fill: parent
                    MouseArea {
                        anchors.fill: parent
                        visible: root.isTrayOpen
                        z: 89
                        onClicked: shell.closeTrayBar()
                    }

                    ActionButton {
                        id: searchPill
                        x: desktopTheme.islandMargin
                        y: desktopTheme.islandMargin
                        width: root.width < 700 ? height : 112
                        height: desktopTheme.notchHeight
                        visible: !shell.isFullscreenActive && !root.ownsPanel
                        text: root.width < 700 ? "" : "Buscar"
                        glyph: ""
                        accessibleLabel: "Buscar aplicativos"
                        background: LiquidGlass { reading: true }
                        onClicked: shell.openSpotlight(root.modelData.name)
                    }

                    // Centered Spotlight Search Modal
                    Spotlight {
                        id: spotlightModal
                        reduceMotion: root.reduced
                        anchors.fill: parent
                        open: root.isSpotlightOpen
                        onCloseRequested: shell.closeSpotlight()
                        z: 160
                    }

                    // Transparent Dismiss Overlay when Floating Chat is expanded
                    MouseArea {
                        id: chatDismissOverlay
                        anchors.fill: parent
                        visible: root.isChatOpen
                        z: 175
                        onClicked: shell.closeChat()
                    }

                    // Transparent Dismiss Overlay when Floating Launcher is expanded
                    MouseArea {
                        id: launcherDismissOverlay
                        anchors.fill: parent
                        visible: root.isLauncherOpen
                        z: 95
                        onClicked: shell.closeLauncher()
                    }

                    // Notification Center & Floating Toast
                    NotificationCenter {
                        id: notifCenter
                        reduceMotion: root.reduced
                        visible: root.isNotifOpen || shell.activeMode === "none"
                        anchors.fill: parent
                        notifications: globalNotifications
                        open: root.isNotifOpen
                        onCloseRequested: shell.closeNotification()
                        z: 140
                    }

                    // Centered Confirmation Dialog Modal (Power / Reboot / Logout actions)
                    ConfirmDialog {
                        id: confirmDialog
                        reduceMotion: root.reduced
                        anchors.fill: parent
                        open: root.isConfirmOpen
                        title: shell.confirmTitle
                        description: shell.confirmDesc
                        icon: shell.confirmIcon
                        onConfirm: () => shell.acceptConfirm()
                        onCancel: () => shell.cancelConfirm()
                        z: 200
                    }

                    // Interactive Dynamic Island Top Bar Container (Floating Pill / Expanded Floating Launcher)
                    Item {
                        id: notchContainer
                        x: root.notchLeft
                        y: desktopTheme.islandMargin
                        width: root.animNotchWidth
                        height: root.animNotchHeight
                        visible: !shell.isFullscreenActive || root.isLauncherOpen
                        z: root.isTrayOpen ? 80 : 100

                        LiquidGlass {
                            anchors.fill: parent
                            radius: root.isLauncherOpen ? 24 : (root.animNotchHeight / 2)
                            reading: true
                            shadowEnabled: true

                            Behavior on radius {
                                enabled: !root.reduced
                                NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                            }
                        }

                        // Relógio / Barra Padrão (visível quando Launcher FECHADO)
                        DefaultBarView {
                            id: defaultBarView
                            anchors.fill: parent
                            clip: true
                            opacity: root.isLauncherOpen ? 0.0 : 1.0
                            visible: opacity > 0.001

                            Behavior on opacity {
                                enabled: !root.reduced
                                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                            }

                            compact: root.width < 700
                            enabled: !root.ownsPanel
                            toggleNotifications: () => shell.toggleNotifications(root.modelData.name)
                            toggleSettings: () => shell.toggleLauncher(root.modelData.name)
                        }

                        // Launcher Flutuante Expandido (visível quando Launcher ABERTO)
                        LauncherBarView {
                            id: launcherBarView
                            anchors.fill: parent
                            clip: true
                            opacity: root.isLauncherOpen ? 1.0 : 0.0
                            visible: opacity > 0.001

                            Behavior on opacity {
                                enabled: !root.reduced
                                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                            }

                            enabled: root.isLauncherOpen
                            activeCategory: root.isLauncherOpen ? shell.activeLauncherTab : "home"
                            onCategoryRequested: tab => shell.activeLauncherTab = tab
                            onSearchRequested: shell.openSpotlight(root.modelData.name)
                            network: globalNetwork
                            bluetooth: globalBluetooth
                            audio: globalAudio
                            gaming: globalGaming
                            wallpaperEngine: globalWallpaper
                            userProfile: globalUserProfile
                            appearance: globalAppearance
                            lockScreen: () => shell.lockScreen()
                            goBack: () => shell.closeLauncher()
                            requestConfirm: (title, desc, action, icon) => shell.requestConfirm(title, desc, action, icon)
                        }

                        // Remain disarmed until the pointer actually leaves the island.
                        Timer {
                            id: notchHoverDwellTimer
                            interval: 250
                            onTriggered: {
                                if (notchHover.hovered && notchHover.allowed)
                                    shell.openLauncherTab("home", root.modelData.name)
                            }
                        }
                        HoverHandler {
                            id: notchHover
                            readonly property bool allowed: globalAppearance.openOnHover && !shell.isFullscreenActive
                                && shell.activeMode === "none" && !topTrayView.isAnyMenuOpen
                            onAllowedChanged: if (!allowed) notchHoverDwellTimer.stop()
                            onHoveredChanged: {
                                if (hovered && allowed) notchHoverDwellTimer.restart()
                                else notchHoverDwellTimer.stop()
                            }
                        }
                    }

                    // Interactive Top-Right System Tray Container (Floating Pill)
                    Item {
                        id: topTrayContainer
                        x: root.trayLeft
                        y: root.trayTop
                        width: root.animTrayWidth
                        height: root.animTrayHeight
                        clip: false
                        visible: (!shell.isFullscreenActive && !root.ownsPanel) || root.isTrayOpen || root.isNotifOpen
                        enabled: !root.ownsPanel || root.isTrayOpen
                        z: 90

                        LiquidGlass {
                            anchors.fill: parent
                            radius: root.animTrayHeight / 2
                            reading: true
                            shadowEnabled: true
                        }

                        TrayBarView {
                            id: topTrayView
                            anchors.fill: parent
                            reduceMotion: root.reduced
                            audio: globalAudio
                            network: globalNetwork
                            availableWidth: Math.max(88, root.notchLeft - 24)
                            overflowOpen: root.isTrayOpen
                            onOverflowRequested: opened => {
                                if (opened) shell.showTrayBar(root.modelData.name)
                                else shell.closeTrayBar()
                            }
                            onSettingsRequested: tab => shell.openLauncherTab(tab, root.modelData.name)
                            notifications: globalNotifications
                            toggleNotifications: () => shell.toggleNotifications(root.modelData.name)
                            onIsAnyMenuOpenChanged: {
                                shell.isTrayMenuOpen = isAnyMenuOpen
                            }
                        }
                    }

                    // Interactive Left Audio Bar Container (Floating Capsule)
                    Item {
                        id: leftAudioBarContainer
                        x: root.audioLeft
                        y: root.audioTop
                        width: root.animAudioWidth
                        height: root.animAudioHeight
                        clip: false
                        visible: shell.isAudioBarOpen || root.animAudioWidth > 0
                        z: 80

                        LiquidGlass {
                            anchors.fill: parent
                            radius: root.animAudioWidth / 2
                            reading: true
                            shadowEnabled: true
                        }

                        HoverHandler {
                            id: sideBarHover
                            onHoveredChanged: {
                                if (hovered) {
                                    shell.audioBarTimer.stop()
                                } else {
                                    if (shell.isAudioBarOpen) {
                                        shell.audioBarTimer.restart()
                                    }
                                }
                            }
                        }

                        AudioBarView {
                            reduceMotion: root.reduced
                            anchors.fill: parent
                            width: 48
                            audio: globalAudio
                            openSettings: () => {
                                shell.isAudioBarOpen = false
                                shell.audioBarTimer.stop()
                                shell.openSettingsTab("sound")
                            }
                        }
                    }

                    // Interactive Bottom Workspace & Chat Container (Dynamic Island Morphing)
                    Item {
                        id: bottomLauncherContainer
                        x: root.launcherLeft
                        y: root.launcherTop
                        width: root.animLauncherWidth
                        height: root.animLauncherHeight
                        clip: false
                        visible: shell.isWorkspaceOpen || root.isChatOpen || root.animLauncherHeight > 0
                        z: root.isChatOpen ? 180 : 70

                        LiquidGlass {
                            anchors.fill: parent
                            radius: root.isChatOpen ? desktopTheme.radiusIsland : ((root.animLauncherHeight <= 48) ? (root.animLauncherHeight / 2) : desktopTheme.radiusIsland)
                            reading: true
                            shadowEnabled: true

                            Behavior on radius {
                                enabled: !root.reduced
                                NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                            }
                        }

                        // Minimalist Bottom Workspace View (visível quando Chat FECHADO)
                        Item {
                            id: bottomWorkspaceView
                            anchors.fill: parent
                            clip: true
                            visible: opacity > 0.001
                            opacity: (!root.isChatOpen && (shell.isWorkspaceOpen || root.animLauncherHeight > 0)) ? 1.0 : 0.0

                            Behavior on opacity {
                                enabled: !root.reduced
                                NumberAnimation { duration: desktopTheme.animDurationFast; easing.type: Easing.OutCubic }
                            }

                            HoverHandler {
                                id: bottomWorkspaceHover
                                enabled: !root.isChatOpen
                                onHoveredChanged: {
                                    if (hovered) {
                                        shell.workspaceBarTimer.stop()
                                    } else {
                                        if (shell.isWorkspaceOpen) {
                                            shell.closeWorkspaceBar()
                                        }
                                    }
                                }
                            }

                            Row {
                                anchors.centerIn: parent
                                spacing: desktopTheme.spacingSm

                                Text {
                                    text: "Área"
                                    color: desktopTheme.textMedium
                                    font.pixelSize: 16
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                WorkspacePills {
                                    width: Math.max(0, root.workspaceTargetWidth - 126)
                                    id: bottomWorkspacePills
                                    anchors.verticalCenter: parent.verticalCenter
                                    activateWorkspace: workspaceId => {
                                        shell.activateWorkspace(workspaceId)
                                        if (!bottomWorkspaceHover.hovered) {
                                            shell.closeWorkspaceBar()
                                        }
                                    }
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 1
                                    height: 22
                                    color: desktopTheme.glassBorderStrong
                                }
                                ActionButton {
                                    anchors.verticalCenter: parent.verticalCenter
                                    glyph: ""
                                    accessibleLabel: "Abrir chat"
                                    flatSurface: true
                                    onClicked: shell.toggleChat(root.modelData.name)
                                }
                            }
                        }

                        // Expanded Bulldoze AI Chat Panel (visível quando Chat ABERTO)
                        ChatPanel {
                            reduceMotion: root.reduced
                            id: chatPanel
                            anchors.fill: parent
                            clip: true
                            theme: desktopTheme
                            open: root.isChatOpen
                            active: root.isChatOpen
                            activateWorkspace: workspaceId => shell.activateWorkspace(workspaceId)
                            onCloseRequested: shell.closeChat()
                            showBackground: false
                            visible: opacity > 0.001
                            opacity: root.isChatOpen ? 1.0 : 0.0

                            Behavior on opacity {
                                enabled: !root.reduced
                                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    // Bottom Center Workspace Trigger Hot Zone
                    Item {
                        id: workspaceBottomTrigger
                        x: Math.round((root.width - Math.max(240, root.workspaceTargetWidth)) / 2)
                        y: root.height - desktopTheme.islandMargin - 28
                        width: Math.max(240, root.workspaceTargetWidth)
                        height: 28 + desktopTheme.islandMargin
                        visible: !shell.isWorkspaceOpen && shell.activeMode === "none" && !shell.isFullscreenActive

                        HoverHandler {
                            onHoveredChanged: {
                                if (hovered && !root.isLauncherOpen && !root.isChatOpen) {
                                    shell.showWorkspaceBar(0)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    LockScreen {
        id: globalLockScreen
        userProfile: globalUserProfile
        reduceMotion: globalAppearance.reduceMotion
    }
}
