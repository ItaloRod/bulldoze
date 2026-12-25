pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland

WlSessionLock {
    id: root

    required property var userProfile
    property bool reduceMotion: false
    property bool authenticating: false
    property string errorMessage: ""

    function lock() {
        root.locked = true
    }

    onLockedChanged: {
        root.errorMessage = ""
        root.authenticating = false
        pam.pendingPassword = ""
        if (!root.locked && pam.active) pam.abort()
    }

    function fail(message) {
        pam.pendingPassword = ""
        root.authenticating = false
        root.errorMessage = message
    }

    function authenticate(password) {
        if (!root.locked || root.authenticating || !password.length) return
        root.authenticating = true
        root.errorMessage = ""
        pam.pendingPassword = password
        if (pam.active && pam.responseRequired) {
            pam.answer()
        } else if (!pam.active && !pam.start()) {
            root.fail("Não foi possível iniciar a autenticação.")
        }
    }

    // Use one PAM conversation for all surfaces, even if the active output changes.
    readonly property PamContext authentication: PamContext {
        id: pam
        config: "login"
        property string pendingPassword: ""

        function answer() {
            if (!root.locked || !responseRequired) return
            if (responseVisible) {
                // Do not expose the password to a non-secret prompt.
                abort()
                root.fail("Solicitação de autenticação não suportada.")
            } else if (pendingPassword.length) {
                const response = pendingPassword
                pendingPassword = ""
                respond(response)
            } else {
                root.fail("Informe a próxima credencial solicitada.")
            }
        }

        onPamMessage: if (responseRequired) answer()
        onCompleted: result => {
            if (!root.locked || !root.authenticating) return
            pendingPassword = ""
            if (result === PamResult.Success) {
                root.locked = false
            } else {
                root.fail(result === PamResult.Failed ? "Senha incorreta. Tente novamente." : "Falha na autenticação. Tente novamente.")
            }
        }
        onError: {
            if (root.locked) root.fail("Erro na autenticação. Tente novamente.")
        }
    }

    property Process power: Process {
        onExited: code => {
            if (code !== 0) root.errorMessage = "Não foi possível executar a ação de energia."
        }
    }

    WlSessionLockSurface {
        color: "#102036"
        SystemClock {
            id: clock
            precision: SystemClock.Minutes
        }

        Image {
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            source: "file://" + Quickshell.env("HOME") + "/.cache/bulldoze/Wallpaper_greeter.png"
            asynchronous: true
            cache: false
            onStatusChanged: {
                if (status === Image.Error) source = "file:///var/lib/greetd/Wallpaper_greeter.png"
            }
        }
        SessionCard {
            now: clock.date
            displayName: root.userProfile.displayName
            avatar: root.userProfile.hasAvatar ? "file://" + root.userProfile.avatarPath : ""
            reduceMotion: root.reduceMotion
            busy: root.authenticating
            errorMessage: root.errorMessage
            onSubmit: password => root.authenticate(password)
            onPowerRequested: action => {
                if (root.authenticating || root.power.running) return
                if (["suspend", "reboot", "poweroff"].includes(action))
                    root.power.exec(["systemctl", action])
            }
        }
    }
}
