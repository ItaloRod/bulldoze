import Quickshell
import Quickshell.Io

// A single greetd conversation and selection serve every monitor.
Scope {
    id: root

    property var users: []
    property var sessions: []
    property int userIndex: 0
    property int sessionIndex: 0
    property bool authenticating: false
    property bool loginSuccess: false
    property string errorMessage: ""
    readonly property var currentUser: users[userIndex] || null
    readonly property var currentSession: sessions[sessionIndex] || null
    readonly property string helper: Quickshell.shellPath("scripts/greetd-client.py")

    function loadList(data) {
        try {
            const list = JSON.parse(data)
            if (Array.isArray(list)) return list
        } catch (e) {}
        return []
    }

    function login(password) {
        if (authenticating || loginSuccess || loginProc.running || !password.length) return
        if (!currentUser?.username || !currentSession?.exec) {
            errorMessage = "Nenhum usuário ou sessão disponível."
            return
        }

        authenticating = true
        errorMessage = ""
        loginProc.pendingPassword = password
        loginProc.exec(["python3", helper, "login", "--user", currentUser.username,
                        "--password-stdin", "--cmd", currentSession.exec])
        if (!loginProc.running) fail("Não foi possível iniciar a autenticação.")
    }

    function fail(message) {
        loginProc.pendingPassword = ""
        authenticating = false
        errorMessage = message
    }

    function power(action) {
        if (authenticating || loginSuccess || powerProc.running) return
        if (["suspend", "reboot", "poweroff"].includes(action))
            powerProc.exec(["systemctl", action])
    }

    Process {
        id: powerProc
        onExited: code => {
            if (code !== 0) root.errorMessage = "Não foi possível executar a ação de energia."
        }
    }

    Process {
        command: ["python3", root.helper, "users"]
        running: true
        stdout: SplitParser {
            onRead: data => root.users = root.loadList(data)
        }
        onExited: () => {
            if (!root.users.length) root.errorMessage = "Nenhuma conta disponível."
        }
    }
    Process {
        command: ["python3", root.helper, "sessions"]
        running: true
        stdout: SplitParser {
            onRead: data => root.sessions = root.loadList(data)
        }
        onExited: () => {
            if (!root.sessions.length) root.errorMessage = "Nenhuma sessão disponível."
        }
    }

    Process {
        id: loginProc
        property string pendingPassword: ""
        stdinEnabled: true
        onStarted: {
            write(pendingPassword + "\n")
            pendingPassword = ""
        }
        stdout: SplitParser {
            onRead: data => {
                if (!root.authenticating) return
                try {
                    const result = JSON.parse(data)
                    if (result.success === true) {
                        root.loginSuccess = true
                        root.authenticating = false
                    } else {
                        root.fail(result.error || "Senha incorreta. Tente novamente.")
                    }
                } catch (e) {
                    root.fail("Resposta inválida do serviço de autenticação.")
                }
            }
        }
        onExited: () => {
            pendingPassword = ""
            if (root.authenticating)
                root.fail("O serviço de autenticação encerrou sem resposta.")
        }
    }
}
