import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Shapes
import "components"
import "components/views"
import "modules"

ShellRoot {
    id: shell

    property string activeMode: "none" // "none" | "launcher" | "settings" | "wallpaper" | "gaming"
    property string activeLauncherTab: "home"
    property alias activeSettingsTab: shell.activeLauncherTab
    property bool isFullscreenActive: false
    property bool isLauncherOpen: false
    property bool isSpotlightOpen: false
    property bool isNotifOpen: false
    property bool isChatOpen: false
    property bool isConfirmOpen: false
    property string confirmTitle: ""
    property string confirmDesc: ""
    property string confirmAction: ""
    property string confirmIcon: ""

    Process {
        id: confirmActionProc
    }

    Process {
        id: hyprEventsProc
        command: [Quickshell.env("HOME") + "/.config/quickshell/bulldoze/scripts/bulldoze-hypr-events.py"]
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
        id: theme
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
            if (ready && !(shell.isLauncherOpen && shell.activeLauncherTab === "sound")) {
                shell.showAudioBar()
            }
        }

        onMutedChanged: {
            if (ready && !(shell.isLauncherOpen && shell.activeLauncherTab === "sound")) {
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
        id: audioBarTimer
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
        id: workspaceBarTimer
        interval: 2000
        repeat: false
        onTriggered: {
            shell.isWorkspaceOpen = false
        }
    }

    property bool isTrayOpen: false
    property bool isTrayMenuOpen: false
    readonly property int trayItemCount: (SystemTray.items && SystemTray.items.values) ? SystemTray.items.values.length : 0

    function showTrayBar() {
        if (shell.isFullscreenActive) return
        if (shell.trayItemCount === 0) return
        shell.isTrayOpen = true
    }

    function closeTrayBar() {
        if (shell.isTrayMenuOpen) return
        shell.isTrayOpen = false
    }

    function toggleTrayBar() {
        if (shell.isTrayOpen) {
            shell.closeTrayBar()
        } else {
            shell.showTrayBar()
        }
    }

    function showAudioBar() {
        if (shell.isFullscreenActive) return
        if (shell.isLauncherOpen && shell.activeLauncherTab === "sound") return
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

    function toggleLauncher() {
        if (shell.isLauncherOpen) {
            shell.closeLauncher()
        } else {
            shell.openLauncherTab("home")
        }
    }

    function openLauncherTab(tab) {
        shell.closeWorkspaceBar()
        shell.closeSpotlight()
        shell.closeNotification()
        shell.closeChat()
        shell.isAudioBarOpen = false
        shell.audioBarTimer.stop()
        shell.activeLauncherTab = tab || "home"
        shell.activeMode = "launcher"
        shell.isLauncherOpen = true
    }

    function openSettingsTab(tab) {
        shell.openLauncherTab(tab)
    }

    function toggleLauncherBar() {
        shell.toggleLauncher()
    }

    function toggleSettings() {
        shell.toggleLauncher()
    }

    function closeLauncher() {
        shell.isLauncherOpen = false
        shell.activeMode = "none"
    }

    function closeActiveMode() {
        shell.closeLauncher()
    }

    function toggleChat() {
        if (shell.isChatOpen) {
            shell.isChatOpen = false
        } else {
            shell.closeLauncher()
            shell.closeSpotlight()
            shell.closeNotification()
            shell.isChatOpen = true
        }
    }
    function closeChat() { shell.isChatOpen = false }

    function toggleSpotlight() {
        if (shell.isSpotlightOpen) {
            shell.closeSpotlight()
        } else {
            shell.closeLauncher()
            shell.closeNotification()
            shell.closeChat()
            shell.isSpotlightOpen = true
        }
    }

    function openSpotlight() {
        shell.closeLauncher()
        shell.closeNotification()
        shell.closeChat()
        shell.isSpotlightOpen = true
    }

    function closeSpotlight() {
        shell.isSpotlightOpen = false
    }

    function toggleNotifications() {
        if (shell.isNotifOpen) {
            shell.closeNotification()
        } else {
            shell.closeSpotlight()
            shell.closeChat()
            shell.isNotifOpen = true
        }
    }

    function openNotifications() {
        shell.closeSpotlight()
        shell.closeChat()
        shell.isNotifOpen = true
    }

    function closeNotification() {
        shell.isNotifOpen = false
    }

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
        shell.closeLauncher()
        shell.closeSpotlight()
        shell.closeNotification()
        shell.closeChat()
        globalLockScreen.lock()
    }

    function requestConfirm(title, desc, action, icon) {
        shell.closeLauncher()
        shell.closeSpotlight()
        shell.closeNotification()
        shell.closeChat()
        shell.confirmTitle = title || "Confirmação"
        shell.confirmDesc = desc || "Deseja realmente prosseguir?"
        shell.confirmAction = action || ""
        shell.confirmIcon = icon || ""
        shell.isConfirmOpen = true
    }

    function cancelConfirm() {
        shell.isConfirmOpen = false
        shell.confirmAction = ""
    }

    function acceptConfirm() {
        const act = shell.confirmAction
        shell.isConfirmOpen = false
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
        function toggleProfile() { shell.openLauncherTab("home") }
        function togglePowerMenu() { shell.openLauncherTab("home") }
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
                WlrLayershell.layer: (shell.isConfirmOpen || shell.isLauncherOpen || shell.isSpotlightOpen || shell.isChatOpen) ? WlrLayer.Overlay : WlrLayer.Top
                WlrLayershell.keyboardFocus: (shell.isConfirmOpen || shell.isLauncherOpen || shell.isSpotlightOpen || shell.isNotifOpen || shell.isChatOpen) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
                exclusiveZone: -1
                focusable: shell.isConfirmOpen || shell.isLauncherOpen || shell.isSpotlightOpen || shell.isNotifOpen || shell.isChatOpen
                visible: (!shell.isFullscreenActive || shell.isLauncherOpen || shell.isSpotlightOpen || shell.isConfirmOpen || shell.isNotifOpen || shell.isChatOpen) && mainContainer.opacity > 0.001
                color: "transparent"

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }

                mask: Region {
                    item: shell.isConfirmOpen ? confirmDialog :
                          shell.isChatOpen ? chatDismissOverlay :
                          shell.isLauncherOpen ? launcherDismissOverlay :
                          shell.isSpotlightOpen ? spotlightModal :
                          shell.isNotifOpen ? notifCenter : null

                    Region {
                        item: (!shell.isFullscreenActive) ? notchContainer : null
                    }

                    Region {
                        item: (!shell.isLauncherOpen && !shell.isFullscreenActive)
                            ? topTrayContainer
                            : null
                    }

                    Region {
                        item: (shell.isAudioBarOpen || root.animAudioWidth > 0) ? leftAudioBarContainer : null
                    }

                    Region {
                        item: (!shell.isNotifOpen && notifCenter.toastVisible) ? notifCenter.toastContainer : null
                    }

                    Region {
                        item: (shell.isWorkspaceOpen || shell.isChatOpen || root.animLauncherHeight > 0)
                            ? bottomLauncherContainer
                            : workspaceBottomTrigger
                    }
                }

                HyprlandFocusGrab {
                    windows: [root]
                    active: shell.isConfirmOpen || shell.isLauncherOpen || shell.isSpotlightOpen || shell.isNotifOpen || shell.isChatOpen
                    onCleared: {
                        if (shell.isConfirmOpen) {
                            shell.cancelConfirm()
                        } else if (shell.isChatOpen) {
                            shell.closeChat()
                        } else if (shell.isSpotlightOpen) {
                            shell.closeSpotlight()
                        } else if (shell.isLauncherOpen) {
                            shell.closeLauncher()
                        } else if (shell.isNotifOpen) {
                            shell.closeNotification()
                        }
                    }
                }

                Theme {
                    id: theme
                }

                // Dynamic Island Top Bar Geometry & Animation (Collapsed vs Expanded Launcher)
                property int collapsedWidth: (defaultBarView && defaultBarView.contentCollapsedWidth > 0) ? defaultBarView.contentCollapsedWidth : 170
                property real targetNotchWidth: shell.isLauncherOpen ? Math.round(root.width * 0.33) : collapsedWidth
                property real targetNotchHeight: shell.isLauncherOpen ? Math.round(root.height * 0.50) : theme.notchHeight

                property real animNotchWidth: targetNotchWidth
                property real animNotchHeight: targetNotchHeight

                Behavior on animNotchWidth {
                    NumberAnimation {
                        duration: shell.isLauncherOpen ? 320 : theme.animDurationFast
                        easing.type: shell.isLauncherOpen ? Easing.OutBack : Easing.OutCubic
                        easing.overshoot: shell.isLauncherOpen ? 1.06 : 1.15
                    }
                }

                Behavior on animNotchHeight {
                    NumberAnimation {
                        duration: shell.isLauncherOpen ? 320 : theme.animDurationFast
                        easing.type: shell.isLauncherOpen ? Easing.OutBack : Easing.OutCubic
                        easing.overshoot: shell.isLauncherOpen ? 1.06 : 1.15
                    }
                }

                readonly property real notchLeft: Math.round((root.width - animNotchWidth) / 2)
                readonly property real notchRight: notchLeft + animNotchWidth

                // System Tray Panel geometry (top-right corner floating pill)
                readonly property int trayHeight: theme.notchHeight
                property int trayTargetWidth: (topTrayView && topTrayView.idealWidth > 0) ? topTrayView.idealWidth : 48
                property real targetTrayWidth: trayTargetWidth
                property real targetTrayHeight: trayHeight

                property real animTrayWidth: targetTrayWidth
                property real animTrayHeight: targetTrayHeight

                Behavior on animTrayWidth {
                    NumberAnimation {
                        duration: theme.animDurationFast
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.05
                    }
                }

                Behavior on animTrayHeight {
                    NumberAnimation {
                        duration: theme.animDurationFast
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.05
                    }
                }

                readonly property real trayRight: root.width - theme.islandMargin
                readonly property real trayLeft: trayRight - animTrayWidth
                readonly property real trayTop: theme.islandMargin
                readonly property real trayBottom: trayTop + animTrayHeight

                // Left Audio Bar Morphing Properties
                property int audioTargetWidth: shell.isAudioBarOpen ? 48 : 0
                property int audioTargetHeight: shell.isAudioBarOpen ? 230 : 0
                property real animAudioWidth: audioTargetWidth
                property real animAudioHeight: audioTargetHeight

                Behavior on animAudioWidth {
                    NumberAnimation {
                        duration: shell.isAudioBarOpen ? theme.animDurationSlow : theme.animDurationExit
                        easing.type: shell.isAudioBarOpen ? Easing.OutBack : Easing.InQuad
                        easing.overshoot: 1.15
                    }
                }

                Behavior on animAudioHeight {
                    NumberAnimation {
                        duration: shell.isAudioBarOpen ? theme.animDurationSlow : theme.animDurationExit
                        easing.type: shell.isAudioBarOpen ? Easing.OutBack : Easing.InQuad
                    }
                }

                readonly property real audioLeft: theme.islandMargin
                readonly property real audioTop: Math.round((root.height - animAudioHeight) / 2)

                // Bottom Workspace Dock
                readonly property real concaveWidth: theme.notchConcaveWidth
                readonly property real concaveHeight: theme.notchConcaveHeight
                readonly property real bottomRadius: theme.notchBottomRadius
                readonly property real topRadius: 18

                readonly property int workspaceCount: {
                    let count = 0
                    for (const ws of Hyprland.workspaces.values) {
                        if (ws && ws.id > 0) count++
                    }
                    return Math.max(1, count)
                }
                readonly property int workspacePillsWidth: 22 + (12 * (workspaceCount - 1))
                property int chatTargetWidth: 640
                property int chatTargetHeight: 480
                property int workspaceTargetWidth: Math.max(116, workspacePillsWidth + (theme.contentInset * 2) + 36)
                property int launcherTargetHeight: shell.isChatOpen ? root.chatTargetHeight : (shell.isWorkspaceOpen ? 32 : 0)
                property int launcherTargetWidth: shell.isChatOpen ? root.chatTargetWidth : root.workspaceTargetWidth
                property real animLauncherHeight: launcherTargetHeight
                property real animLauncherWidth: launcherTargetWidth

                Behavior on animLauncherHeight {
                    NumberAnimation {
                        duration: shell.isChatOpen ? 320 : (shell.isWorkspaceOpen ? theme.animDurationNormal : theme.animDurationExit)
                        easing.type: (shell.isChatOpen || shell.isWorkspaceOpen) ? Easing.OutBack : Easing.InQuad
                        easing.overshoot: shell.isChatOpen ? 1.05 : 1.15
                    }
                }

                Behavior on animLauncherWidth {
                    NumberAnimation {
                        duration: shell.isChatOpen ? 320 : (shell.isWorkspaceOpen ? theme.animDurationNormal : theme.animDurationExit)
                        easing.type: (shell.isChatOpen || shell.isWorkspaceOpen) ? Easing.OutBack : Easing.InQuad
                        easing.overshoot: shell.isChatOpen ? 1.05 : 1.15
                    }
                }

                readonly property real launcherLeft: Math.round((root.width - animLauncherWidth) / 2)
                readonly property real launcherRight: launcherLeft + animLauncherWidth
                readonly property real launcherTop: root.height - theme.islandMargin - animLauncherHeight

                Item {
                    id: mainContainer
                    anchors.fill: parent
                    opacity: (shell.isFullscreenActive && !shell.isLauncherOpen && !shell.isSpotlightOpen && !shell.isConfirmOpen && !shell.isNotifOpen && !shell.isChatOpen) ? 0.0 : 1.0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: theme.animDurationNormal
                            easing.type: Easing.OutCubic
                        }
                    }

                    // Centered Spotlight Search Modal
                    Spotlight {
                        id: spotlightModal
                        anchors.fill: parent
                        open: shell.isSpotlightOpen
                        onCloseRequested: shell.closeSpotlight()
                        z: 160
                    }

                    // Transparent Dismiss Overlay when Floating Chat is expanded
                    MouseArea {
                        id: chatDismissOverlay
                        anchors.fill: parent
                        visible: shell.isChatOpen
                        z: 175
                        onClicked: shell.closeChat()
                    }

                    // Transparent Dismiss Overlay when Floating Launcher is expanded
                    MouseArea {
                        id: launcherDismissOverlay
                        anchors.fill: parent
                        visible: shell.isLauncherOpen
                        z: 95
                        onClicked: shell.closeLauncher()
                    }

                    // Notification Center & Floating Toast
                    NotificationCenter {
                        id: notifCenter
                        anchors.fill: parent
                        notifications: globalNotifications
                        open: shell.isNotifOpen
                        onCloseRequested: shell.closeNotification()
                        z: 140
                    }

                    // Centered Confirmation Dialog Modal (Power / Reboot / Logout actions)
                    ConfirmDialog {
                        id: confirmDialog
                        anchors.fill: parent
                        open: shell.isConfirmOpen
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
                        y: theme.islandMargin
                        width: root.animNotchWidth
                        height: root.animNotchHeight
                        visible: !shell.isFullscreenActive
                        z: 100

                        LiquidGlass {
                            anchors.fill: parent
                            radius: shell.isLauncherOpen ? 24 : (root.animNotchHeight / 2)
                            fillColor: shell.isLauncherOpen ? theme.glassFillDark : theme.glassFill
                            shadowEnabled: true

                            Behavior on radius {
                                NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                            }
                        }

                        // Relógio / Barra Padrão (visível quando Launcher FECHADO)
                        DefaultBarView {
                            id: defaultBarView
                            anchors.fill: parent
                            clip: true
                            opacity: shell.isLauncherOpen ? 0.0 : 1.0
                            visible: opacity > 0.001

                            Behavior on opacity {
                                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                            }

                            gaming: globalGaming
                            notifications: globalNotifications
                            userProfile: globalUserProfile

                            activateLauncher: () => shell.toggleLauncher()
                            activateWorkspace: workspaceId => shell.activateWorkspace(workspaceId)
                            toggleNotifications: () => shell.toggleNotifications()
                            toggleSettings: () => shell.toggleLauncher()
                        }

                        // Launcher Flutuante Expandido (visível quando Launcher ABERTO)
                        LauncherBarView {
                            id: launcherBarView
                            anchors.fill: parent
                            clip: true
                            opacity: shell.isLauncherOpen ? 1.0 : 0.0
                            visible: opacity > 0.001

                            Behavior on opacity {
                                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                            }

                            activeCategory: shell.activeLauncherTab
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

                        // Dwell Timer de 250ms para acionamento suave no hover
                        Timer {
                            id: notchHoverDwellTimer
                            interval: 250
                            repeat: false
                            onTriggered: {
                                if (notchHover.hovered && !shell.isLauncherOpen && !shell.isFullscreenActive) {
                                    shell.openLauncherTab("home")
                                }
                            }
                        }

                        HoverHandler {
                            id: notchHover
                            enabled: !shell.isLauncherOpen
                            onHoveredChanged: {
                                if (hovered) {
                                    notchHoverDwellTimer.restart()
                                } else {
                                    notchHoverDwellTimer.stop()
                                }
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
                        visible: !shell.isFullscreenActive && !shell.isLauncherOpen
                        z: 90

                        LiquidGlass {
                            anchors.fill: parent
                            radius: root.animTrayHeight / 2
                            fillColor: theme.glassFillDark
                            shadowEnabled: true
                        }

                        TrayBarView {
                            id: topTrayView
                            anchors.centerIn: parent
                            notifications: globalNotifications
                            toggleNotifications: () => shell.toggleNotifications()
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
                            fillColor: theme.glassFillDark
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
                        visible: shell.isWorkspaceOpen || shell.isChatOpen || root.animLauncherHeight > 0
                        z: shell.isChatOpen ? 180 : 70

                        LiquidGlass {
                            anchors.fill: parent
                            radius: shell.isChatOpen ? theme.radiusIsland : ((root.animLauncherHeight <= 48) ? (root.animLauncherHeight / 2) : theme.radiusIsland)
                            fillColor: theme.glassFillDark
                            shadowEnabled: true

                            Behavior on radius {
                                NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                            }
                        }

                        // Minimalist Bottom Workspace View (visível quando Chat FECHADO)
                        Item {
                            id: bottomWorkspaceView
                            anchors.fill: parent
                            clip: true
                            visible: opacity > 0.001
                            opacity: (!shell.isChatOpen && (shell.isWorkspaceOpen || root.animLauncherHeight > 0)) ? 1.0 : 0.0

                            Behavior on opacity {
                                NumberAnimation { duration: theme.animDurationFast; easing.type: Easing.OutCubic }
                            }

                            HoverHandler {
                                id: bottomWorkspaceHover
                                enabled: !shell.isChatOpen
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
                                spacing: theme.spacingSm

                                WorkspacePills {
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
                                    width: 1
                                    height: 12
                                    color: theme.glassBorderSubtle
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    width: 20
                                    height: 20
                                    radius: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: aiBtnMouse.containsMouse ? theme.hoverFill : "transparent"
                                    scale: aiBtnMouse.pressed ? 0.90 : (aiBtnMouse.containsMouse ? 1.15 : 1.0)

                                    Behavior on scale { NumberAnimation { duration: theme.animDurationFast; easing.type: Easing.OutBack } }
                                    Behavior on color { ColorAnimation { duration: theme.animDurationFast } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰚩"
                                        font.pixelSize: 12
                                        color: aiBtnMouse.containsMouse ? theme.textStrong : theme.textMuted
                                    }

                                    MouseArea {
                                        id: aiBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: shell.toggleChat()
                                    }
                                }
                            }
                        }

                        // Expanded Bulldoze AI Chat Panel (visível quando Chat ABERTO)
                        ChatPanel {
                            id: chatPanel
                            anchors.fill: parent
                            clip: true
                            theme: theme
                            open: shell.isChatOpen
                            active: modelData === Quickshell.screens[0]
                            activateWorkspace: workspaceId => shell.activateWorkspace(workspaceId)
                            onCloseRequested: shell.closeChat()
                            showBackground: false
                            visible: opacity > 0.001
                            opacity: shell.isChatOpen ? 1.0 : 0.0

                            Behavior on opacity {
                                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    // Bottom Center Workspace Trigger Hot Zone
                    Item {
                        id: workspaceBottomTrigger
                        x: Math.round((root.width - Math.max(240, root.workspaceTargetWidth)) / 2)
                        y: root.height - theme.islandMargin - 28
                        width: Math.max(240, root.workspaceTargetWidth)
                        height: 28 + theme.islandMargin
                        visible: !shell.isWorkspaceOpen && !shell.isLauncherOpen && !shell.isConfirmOpen && !shell.isChatOpen

                        HoverHandler {
                            onHoveredChanged: {
                                if (hovered && !shell.isLauncherOpen && !shell.isChatOpen) {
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
    }
}
