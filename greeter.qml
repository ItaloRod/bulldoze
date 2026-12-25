pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "components"

ShellRoot {
    Greeter { id: auth }
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData
            WlrLayershell.namespace: "bulldoze-greeter"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            color: "#102036"
            focusable: true
            exclusiveZone: -1

            Image {
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                source: "file:///var/lib/greetd/Wallpaper_greeter.png"
                asynchronous: true
                cache: false
            }
            SessionCard {
                login: true
                visible: !auth.loginSuccess
                now: clock.date
                users: auth.users
                sessions: auth.sessions
                userIndex: auth.userIndex
                sessionIndex: auth.sessionIndex
                displayName: auth.currentUser?.displayName || auth.currentUser?.username || "Usuário"
                avatar: auth.currentUser?.avatar ? "file://" + auth.currentUser.avatar : ""
                errorMessage: auth.errorMessage
                busy: auth.authenticating || auth.loginSuccess
                onSelectUser: index => {
                    auth.userIndex = index
                    auth.errorMessage = ""
                }
                onSelectSession: index => {
                    auth.sessionIndex = index
                    auth.errorMessage = ""
                }
                onSubmit: password => auth.login(password)
                onPowerRequested: action => auth.power(action)
            }
        }
    }
}
