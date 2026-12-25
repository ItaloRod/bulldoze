import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "."

Item {
    id: root
    property bool reduceMotion: false
    required property var theme
    property bool open: false
    property bool active: true
    property bool busy: false
    property int generationSeconds: 0
    property string pendingInput: ""
    property bool diagnoseRequested: false
    property string pendingOutput: ""
    property string pendingError: ""
    property bool isThinkingBubble: false
    property string liveStepText: ""
    property bool isStreamingText: false
    property string streamingVisibleText: ""
    property string streamingFullText: ""
    property int streamingIndex: 0
    property int dotsPhase: 0
    property var conversation: [{ role: "assistant", content: "E aí! Bulldoze na área. Quer bater um papo, trocar uma ideia ou abrir algum jogo/app?" }]
    signal closeRequested()

    property bool showBackground: false
    property var activateWorkspace: null

    // Agent Approval & Rejection Execution
    property string approveOutput: ""
    property string approveError: ""
    property bool approving: false
    property string rejectOutput: ""
    property string rejectError: ""
    property bool rejecting: false
    property bool speaking: false
    property bool speakMode: true
    property var availableVoices: ["cadu", "alex", "santa", "faber"]
    property var voiceLabels: ({ "cadu": "Cadu", "alex": "Alex (Kokoro)", "santa": "Santa (Kokoro)", "faber": "Faber" })
    property int selectedVoiceIdx: 0
    property string sessionLoadOutput: ""
    property string pendingSessionSaveJson: ""

    readonly property string bulldozeBin: Quickshell.env("BULLDOZE_AI_BIN") || (Quickshell.env("HOME") + "/.cargo/bin/bulldoze-ai")

    Component.onCompleted: {
        sessionLoadProc.command = [root.bulldozeBin, "agent", "session-load"]
        sessionLoadProc.running = true
    }

    function saveSessionToDisk() {
        let clean = root.conversation
            .filter(m => !(m.isLiveBubble && !m.content && !m.statusCard))
            .map(m => ({
                role: m.role || "assistant",
                content: m.content || "",
                steps: m.steps || [],
                pendingAction: m.pendingAction || null,
                durationMs: m.durationMs || 0,
                elevationAdvice: m.elevationAdvice || null,
                uncertainties: m.uncertainties || [],
                statusCard: m.statusCard || null
            }))
        if (clean.length === 0) return
        root.pendingSessionSaveJson = JSON.stringify(clean)
        if (!sessionSaveProc.running) {
            sessionSaveProc.command = [root.bulldozeBin, "agent", "session-save", "--stdin"]
            sessionSaveProc.running = true
        }
    }

    function cleanExecutorOutput(rawText) {
        if (!rawText) return ""
        let lines = String(rawText).split("\n")
        let filtered = []
        for (let i = 0; i < lines.length; i++) {
            let t = lines[i].trim()
            if (!t) continue
            if (t.startsWith("Proposta #") && t.indexOf("aprovada") !== -1) continue
            if (t.startsWith("Executada em:")) continue
            if (t === "Saída:" || t === "Erros:") continue
            filtered.push(lines[i])
        }
        return filtered.join("\n").trim()
    }

    function escapeHtml(str) {
        return String(str || "")
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;")
    }

    function formatInlineMarkdown(line) {
        let out = escapeHtml(line)
        // Inline code `...`
        out = out.replace(/`([^`\n]+)`/g, "<span style=\"font-family: monospace; font-size: 11px; background-color: #22FFFFFF; color: #F8FAFC;\">&nbsp;$1&nbsp;</span>")
        // Bold **...**
        out = out.replace(/\*\*([^*]+)\*\*/g, "<b style=\"color: #F4FFFFFF;\">$1</b>")
        // Italic *...*
        out = out.replace(/(^|[^*])\*([^*\n]+)\*/g, "$1<i>$2</i>")
        return out
    }

    function formatMessageHtml(rawText) {
        if (!rawText) return ""
        let text = String(rawText).replace(/\r\n/g, "\n").trim()
        if (!text) return ""

        let segments = text.split(/```/)
        let htmlParts = []

        for (let idx = 0; idx < segments.length; idx++) {
            let seg = segments[idx]
            if (idx % 2 === 1) {
                // Code block
                let firstNewline = seg.indexOf("\n")
                let codeBody = firstNewline !== -1 ? seg.slice(firstNewline + 1) : seg
                let cleanCode = escapeHtml(codeBody.replace(/^\n+|\n+$/g, ""))
                if (cleanCode) {
                    htmlParts.push(
                        "<table width=\"100%\" cellspacing=\"0\" cellpadding=\"6\" style=\"background-color: #24000000; margin-top: 4px; margin-bottom: 4px;\"><tr><td style=\"font-family: monospace; font-size: 10px; color: #CBD5E1; white-space: pre-wrap;\">" +
                        cleanCode.replace(/\n/g, "<br/>") +
                        "</td></tr></table>"
                    )
                }
            } else {
                // Regular markdown paragraphs / lists / headers
                let lines = seg.split("\n")
                let paraLines = []
                for (let j = 0; j < lines.length; j++) {
                    let rawLine = lines[j]
                    let trimmed = rawLine.trim()
                    if (!trimmed) {
                        if (paraLines.length > 0) {
                            htmlParts.push("<div style=\"margin-bottom: 4px;\">" + paraLines.join("<br/>") + "</div>")
                            paraLines = []
                        }
                        continue
                    }
                    // Headings #, ##, ###
                    let headingMatch = trimmed.match(/^(#{1,4})\s+(.*)$/)
                    if (headingMatch) {
                        if (paraLines.length > 0) {
                            htmlParts.push("<div style=\"margin-bottom: 4px;\">" + paraLines.join("<br/>") + "</div>")
                            paraLines = []
                        }
                        htmlParts.push("<div style=\"font-size: 12px; font-weight: 600; color: #F4FFFFFF; margin-top: 4px; margin-bottom: 2px;\">" + formatInlineMarkdown(headingMatch[2]) + "</div>")
                        continue
                    }
                    // Bullet list - or *
                    let bulletMatch = trimmed.match(/^[-*•]\s+(.*)$/)
                    if (bulletMatch) {
                        paraLines.push("<span style=\"color: #94A3B8;\">•</span> " + formatInlineMarkdown(bulletMatch[1]))
                        continue
                    }
                    // Numbered list 1.
                    let numMatch = trimmed.match(/^(\d+)\.\s+(.*)$/)
                    if (numMatch) {
                        paraLines.push("<span style=\"color: #94A3B8; font-weight: 600;\">" + numMatch[1] + ".</span> " + formatInlineMarkdown(numMatch[2]))
                        continue
                    }
                    paraLines.push(formatInlineMarkdown(trimmed))
                }
                if (paraLines.length > 0) {
                    htmlParts.push("<div style=\"margin-bottom: 2px;\">" + paraLines.join("<br/>") + "</div>")
                }
            }
        }
        return "<div style=\"font-size: 12px; line-height: 130%; color: #E2FFFFFF;\">" + htmlParts.join("") + "</div>"
    }

    function approveAction(proposalId, approvalPhrase) {
        if (approving || rejecting) return
        approving = true
        approveOutput = ""
        approveError = ""
        approveProc.command = [
            root.bulldozeBin,
            "agent", "approve", proposalId, "--phrase", approvalPhrase
        ]
        approveProc.running = true
    }

    function rejectAction(proposalId) {
        if (approving || rejecting) return
        rejecting = true
        rejectOutput = ""
        rejectError = ""
        rejectProc.command = [
            root.bulldozeBin,
            "agent", "reject", proposalId
        ]
        rejectProc.running = true
    }

    property string speakError: ""
    property bool speakStoppedByUser: false

    function stopSpeaking() {
        if (speakProc.running || root.speaking) {
            root.speakStoppedByUser = true
            speakProc.running = false
            root.speaking = false
            cleanupProc.command = ["pkill", "-f", "bulldoze-tts-"]
            cleanupProc.running = true
        }
    }

    function speakText(textToSpeak) {
        if (!textToSpeak) return
        if (speakProc.running) {
            stopSpeaking()
        }
        let voiceId = root.availableVoices[root.selectedVoiceIdx] || "cadu"
        root.speakStoppedByUser = false
        root.speakError = ""
        root.speaking = true
        speakProc.command = [
            root.bulldozeBin,
            "agent", "speak", "--voice", voiceId, textToSpeak
        ]
        speakProc.running = true
    }

    function cycleAndPreviewVoice() {
        root.selectedVoiceIdx = (root.selectedVoiceIdx + 1) % root.availableVoices.length
        let voiceId = root.availableVoices[root.selectedVoiceIdx]
        let label = root.voiceLabels[voiceId] || voiceId
        root.speakText("E aí! Essa é a voz " + label + " do Bulldoze. O que achou desse timbre?")
    }

    // Voice Push-to-Talk (Fase 11)
    readonly property string whisperModelPath: Quickshell.env("BULLDOZE_WHISPER_MODEL") || (Quickshell.env("HOME") + "/.local/share/bulldoze-ai/models/ggml-base.bin")
    readonly property bool voiceSupported: (Quickshell.env("BULLDOZE_WHISPER_MODEL") !== "" && Quickshell.env("BULLDOZE_WHISPER_MODEL") !== undefined) || (Quickshell.env("HOME") !== "" && Quickshell.env("HOME") !== undefined)
    property bool isRecording: false
    property bool isTranscribing: false
    property string currentVoiceFile: ""
    property double recordingStartTime: 0
    property string voiceOutput: ""
    property string voiceError: ""

    onOpenChanged: {
        if (open) {
            Qt.callLater(() => input.forceActiveFocus())
        }
    }

    function finishStreamingImmediately(interruptedText) {
        if (!root.isStreamingText && !root.isThinkingBubble) return
        root.isThinkingBubble = false
        root.liveStepText = ""
        root.isStreamingText = false
        if (interruptedText !== undefined) {
            let next = root.conversation.slice()
            if (next.length > 0 && next[next.length - 1].isLiveBubble) {
                let last = Object.assign({}, next[next.length - 1])
                last.content = interruptedText
                last.isLiveBubble = false
                next[next.length - 1] = last
                root.conversation = next
            }
        }
        root.streamingVisibleText = ""
        root.streamingFullText = ""
        root.streamingIndex = 0
        root.busy = false
        root.generationSeconds = 0
        root.saveSessionToDisk()
        Qt.callLater(() => {
            messages.positionViewAtEnd()
            input.forceActiveFocus()
        })
    }

    function resetConversation() {
        if (isRecording) {
            cancelRecording()
        }
        if (transcribeProc.running) {
            transcribeProc.running = false
        }
        if (chatProc.running) {
            chatProc.running = false
        }
        if (approveProc.running) {
            approveProc.running = false
        }
        if (rejectProc.running) {
            rejectProc.running = false
        }
        stopSpeaking()
        root.busy = false
        root.isThinkingBubble = false
        root.liveStepText = ""
        root.isStreamingText = false
        root.streamingVisibleText = ""
        root.streamingFullText = ""
        root.streamingIndex = 0
        root.approving = false
        root.rejecting = false
        root.speaking = false
        root.isTranscribing = false
        root.pendingInput = ""
        root.pendingOutput = ""
        root.pendingError = ""
        root.generationSeconds = 0
        root.conversation = [{ role: "assistant", content: "Quadro limpo! Manda a boa: o que a gente vai aprontar agora?" }]
        input.text = ""
        sessionClearProc.command = [root.bulldozeBin, "agent", "session-clear"]
        sessionClearProc.running = true
        Qt.callLater(() => input.forceActiveFocus())
    }

    function stopMessage() {
        stopSpeaking()
        if (chatProc.running) {
            chatProc.running = false
        }
        if (root.isStreamingText) {
            let partial = root.streamingVisibleText.trim()
            let stoppedText = partial ? (partial + " …\n\n[Resposta interrompida]") : "[Resposta interrompida pelo usuário]"
            finishStreamingImmediately(stoppedText)
            return
        }
        let answer = root.pendingOutput.trim()
        if (!root.diagnoseRequested && answer) {
            try { answer = JSON.parse(answer) } catch (error) { }
        }
        if (!answer) {
            answer = "[Resposta interrompida pelo usuário]"
        } else {
            answer += "\n\n[Resposta interrompida pelo usuário]"
        }
        root.isThinkingBubble = false
        root.liveStepText = ""
        root.isStreamingText = false
        let next = root.conversation.slice()
        if (next.length > 0 && next[next.length - 1].isLiveBubble) {
            next[next.length - 1] = { role: "assistant", content: answer, isLiveBubble: false, steps: [], pendingAction: null, durationMs: 0 }
        } else {
            next.push({ role: "assistant", content: answer })
        }
        root.conversation = next
        root.busy = false
        root.pendingInput = ""
        root.pendingOutput = ""
        root.pendingError = ""
        root.saveSessionToDisk()
        Qt.callLater(() => input.forceActiveFocus())
    }

    function sendMessage() {
        const text = input.text.trim()
        if (!text) return
        if (text === "/clear" || text === "/new" || text === "/reset") {
            resetConversation()
            return
        }
        if (busy) return
        stopSpeaking()
        input.text = ""
        let historyForBackend = conversation
            .filter(m => !(m.isLiveBubble && !m.content))
            .map(m => m.isLiveBubble ? Object.assign({}, m, { isLiveBubble: false }) : m)
        historyForBackend.push({ role: "user", content: text })
        if (historyForBackend.length > 16) historyForBackend = historyForBackend.slice(historyForBackend.length - 16)
        diagnoseRequested = text === "/diagnose"
        pendingInput = diagnoseRequested ? "" : JSON.stringify(historyForBackend)
        pendingOutput = ""
        pendingError = ""
        generationSeconds = 0
        dotsPhase = 0
        isThinkingBubble = true
        liveStepText = "🧠 Analisando pedido..."
        isStreamingText = false
        streamingVisibleText = ""
        streamingFullText = ""
        streamingIndex = 0
        let next = historyForBackend.slice()
        next.push({
            role: "assistant",
            content: "",
            isLiveBubble: true,
            steps: [],
            pendingAction: null,
            durationMs: 0,
            elevationAdvice: null,
            uncertainties: [],
            statusCard: null
        })
        conversation = next
        busy = true
        chatProc.running = true
        Qt.callLater(() => messages.positionViewAtEnd())
    }

    function startRecording() {
        if (!voiceSupported || busy || isRecording || isTranscribing) return
        stopSpeaking()
        root.speakMode = true
        const runtimeDir = Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/1000"
        currentVoiceFile = runtimeDir + "/bulldoze-voice-" + Date.now() + ".wav"
        recordingStartTime = Date.now()
        isRecording = true
        recordProc.command = ["/usr/bin/pw-record", "--rate", "16000", "--channels", "1", "--format", "s16", "--container", "wav", currentVoiceFile]
        recordProc.running = true
    }

    function stopRecordingAndTranscribe() {
        if (!isRecording) return
        isRecording = false
        if (recordProc.running) {
            recordProc.running = false
        }
        const duration = Date.now() - recordingStartTime
        if (duration < 350) {
            cancelRecording()
            return
        }
        transcribeDelayTimer.restart()
    }

    function cancelRecording() {
        isRecording = false
        if (recordProc.running) {
            recordProc.running = false
        }
        if (currentVoiceFile) {
            cleanupProc.command = ["rm", "-f", currentVoiceFile]
            cleanupProc.running = true
            currentVoiceFile = ""
        }
    }

    Timer {
        id: transcribeDelayTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (!root.currentVoiceFile) return
            root.voiceOutput = ""
            root.voiceError = ""
            root.isTranscribing = true
            transcribeProc.command = [
                root.bulldozeBin,
                "voice", "transcribe", root.currentVoiceFile
            ]
            transcribeProc.running = true
        }
    }

    Process {
        id: recordProc
        command: []
        stdout: SplitParser { }
        stderr: SplitParser { }
    }

    Process {
        id: cleanupProc
        command: []
        stdout: SplitParser { }
        stderr: SplitParser { }
    }

    Process {
        id: sessionLoadProc
        command: []
        stdout: SplitParser {
            onRead: data => { root.sessionLoadOutput += data + "\n" }
        }
        stderr: SplitParser { }
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                let raw = root.sessionLoadOutput.trim()
                root.sessionLoadOutput = ""
                if (raw && raw !== "[]") {
                    try {
                        let parsed = JSON.parse(raw)
                        if (Array.isArray(parsed) && parsed.length > 0) {
                            root.conversation = parsed
                            Qt.callLater(() => messages.positionViewAtEnd())
                        }
                    } catch (e) { }
                }
            }
        }
    }

    Process {
        id: sessionSaveProc
        command: []
        stdinEnabled: true
        stdout: SplitParser { }
        stderr: SplitParser { }
        onRunningChanged: {
            if (running && root.pendingSessionSaveJson) {
                write(root.pendingSessionSaveJson + "\n")
                root.pendingSessionSaveJson = ""
            }
        }
    }

    Process {
        id: sessionClearProc
        command: []
        stdout: SplitParser { }
        stderr: SplitParser { }
    }

    Process {
        id: speakProc
        command: []
        stdout: SplitParser { }
        stderr: SplitParser {
            onRead: data => { root.speakError += data + "\n" }
        }
        onExited: (exitCode, exitStatus) => {
            root.speaking = false
            if (exitCode !== 0 && !root.speakStoppedByUser) {
                let err = root.speakError.trim() || ("Código " + exitCode)
                let next = root.conversation.slice()
                next.push({
                    role: "assistant",
                    content: "",
                    statusCard: {
                        kind: "warning",
                        title: "Aviso na síntese de voz (TTS)",
                        subtitle: "",
                        detail: err
                    }
                })
                root.conversation = next
                Qt.callLater(() => messages.positionViewAtEnd())
            }
            root.speakStoppedByUser = false
        }
    }

    Process {
        id: transcribeProc
        command: []
        stdout: SplitParser {
            onRead: data => {
                root.voiceOutput += data + "\n"
            }
        }
        stderr: SplitParser {
            onRead: data => {
                root.voiceError += data + "\n"
            }
        }
        onExited: (exitCode, exitStatus) => {
            root.isTranscribing = false
            root.currentVoiceFile = ""
            if (exitCode === 0) {
                const transcript = root.voiceOutput.trim()
                if (transcript.length > 0) {
                    input.text = transcript
                    root.sendMessage()
                }
            } else {
                let err = root.voiceError.trim() || root.voiceOutput.trim() || ("Código " + exitCode)
                let next = root.conversation.slice()
                next.push({
                    role: "assistant",
                    content: "",
                    statusCard: {
                        kind: "warning",
                        title: "Não foi possível transcrever o áudio",
                        subtitle: "Whisper local",
                        detail: err
                    }
                })
                root.conversation = next
            }
        }
    }

    Process {
        id: approveProc
        command: []
        stdout: SplitParser {
            onRead: data => { root.approveOutput += data + "\n" }
        }
        stderr: SplitParser {
            onRead: data => { root.approveError += data + "\n" }
        }
        onExited: (exitCode, exitStatus) => {
            root.approving = false
            let approvedAction = null
            let next = root.conversation.slice().map(m => {
                if (m.pendingAction) {
                    approvedAction = m.pendingAction
                    return Object.assign({}, m, { pendingAction: null })
                }
                return m
            })
            let toolName = approvedAction && approvedAction.tool_name ? approvedAction.tool_name : "ação"
            let target = approvedAction && approvedAction.target ? approvedAction.target : ""
            let effects = approvedAction && approvedAction.expected_effects ? approvedAction.expected_effects : ""
            if (exitCode === 0) {
                let cleanOut = root.cleanExecutorOutput(root.approveOutput)
                let title = "Ação aprovada e concluída"
                let spokenMsg = "Pronto! Ação aprovada e executada com sucesso."
                if (toolName === "write_file") {
                    title = "Arquivo gravado com sucesso"
                    spokenMsg = "Pronto! O arquivo foi gravado com sucesso."
                } else if (toolName === "edit_file") {
                    title = "Edição aplicada com sucesso"
                    spokenMsg = "Pronto! A edição no arquivo foi aplicada com sucesso."
                } else if (toolName === "run_command") {
                    title = "Comando aprovado e executado"
                    spokenMsg = "Pronto! Comando aprovado e executado com sucesso."
                }
                next.push({
                    role: "assistant",
                    content: "",
                    steps: [],
                    pendingAction: null,
                    durationMs: 0,
                    statusCard: {
                        kind: "success",
                        title: title,
                        subtitle: target || effects || "",
                        detail: cleanOut
                    }
                })
                if (root.speakMode) {
                    root.speakText(spokenMsg)
                }
            } else {
                let rawErr = (root.approveError.trim() + "\n" + root.approveOutput.trim()).trim()
                let cleanErr = root.cleanExecutorOutput(rawErr) || ("Falha na execução (código " + exitCode + ")")
                next.push({
                    role: "assistant",
                    content: "",
                    steps: [],
                    pendingAction: null,
                    durationMs: 0,
                    statusCard: {
                        kind: "error",
                        title: "Não foi possível concluir a ação",
                        subtitle: target ? ("Alvo: " + target) : "",
                        detail: cleanErr
                    }
                })
                if (root.speakMode) {
                    root.speakText("Não consegui concluir a ação aprovada. Confira o detalhe na tela.")
                }
            }
            root.conversation = next
            root.saveSessionToDisk()
            Qt.callLater(() => messages.positionViewAtEnd())
        }
    }

    Process {
        id: rejectProc
        command: []
        stdout: SplitParser {
            onRead: data => { root.rejectOutput += data + "\n" }
        }
        stderr: SplitParser {
            onRead: data => { root.rejectError += data + "\n" }
        }
        onExited: (exitCode, exitStatus) => {
            root.rejecting = false
            let next = root.conversation.slice().map(m => {
                if (m.pendingAction) {
                    return Object.assign({}, m, { pendingAction: null })
                }
                return m
            })
            next.push({
                role: "assistant",
                content: "",
                steps: [],
                pendingAction: null,
                durationMs: 0,
                statusCard: {
                    kind: "info",
                    title: "Proposta recusada e descartada",
                    subtitle: "Nenhuma alteração foi feita no sistema.",
                    detail: ""
                }
            })
            root.conversation = next
            root.saveSessionToDisk()
            Qt.callLater(() => messages.positionViewAtEnd())
        }
    }

    Process {
        id: chatProc
        command: root.diagnoseRequested
            ? [root.bulldozeBin, "diagnose"]
            : [root.bulldozeBin, "agent", "--stdin", "--json"]
        stdinEnabled: !root.diagnoseRequested
        stdout: SplitParser {
            onRead: data => {
                root.pendingOutput += data + "\n"
            }
        }
        stderr: SplitParser {
            onRead: data => {
                let line = data.trim()
                if (line.startsWith("[BULLDOZE_STEP] ")) {
                    root.liveStepText = line.slice(16).trim()
                } else {
                    root.pendingError += data + "\n"
                }
            }
        }
        onRunningChanged: {
            if (running && root.pendingInput) {
                write(root.pendingInput + "\n")
                root.pendingInput = ""
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (!root.busy) return
            let raw = root.pendingOutput.trim()
            let next = root.conversation.slice()
            let meta = {
                role: "assistant",
                content: "",
                isLiveBubble: true,
                steps: [],
                pendingAction: null,
                durationMs: 0,
                elevationAdvice: null,
                uncertainties: [],
                statusCard: null
            }
            let answer = ""

            if (root.diagnoseRequested) {
                answer = raw || "Diagnóstico concluído."
            } else {
                let parsed = null
                try {
                    parsed = JSON.parse(raw)
                } catch (e) { }

                if (parsed && typeof parsed === "object" && (parsed.final_answer !== undefined || parsed.steps !== undefined)) {
                    answer = parsed.final_answer || (parsed.steps && parsed.steps.length > 0 ? "Investigação concluída." : "Sem resposta do modelo.")
                    meta.steps = parsed.steps || []
                    meta.pendingAction = parsed.pending_action || null
                    meta.durationMs = parsed.total_duration_ms || 0
                    meta.elevationAdvice = parsed.elevation_advice || null
                    meta.uncertainties = parsed.uncertainties || []
                } else {
                    answer = raw
                    if (!answer) {
                        let errDetail = root.pendingError.trim() || ("Processo encerrou com código " + exitCode)
                        meta.statusCard = {
                            kind: "error",
                            title: "Falha ao processar a resposta",
                            subtitle: "",
                            detail: errDetail
                        }
                    }
                }
            }

            meta.content = answer
            if (next.length > 0 && next[next.length - 1].isLiveBubble) {
                next[next.length - 1] = meta
            } else {
                next.push(meta)
            }
            root.conversation = next
            root.isThinkingBubble = false
            root.liveStepText = ""
            root.streamingFullText = answer
            root.streamingVisibleText = ""
            root.streamingIndex = 0
            root.isStreamingText = answer.length > 0
            if (!root.isStreamingText) {
                root.busy = false
                root.generationSeconds = 0
                root.saveSessionToDisk()
            }
            if (root.speakMode && answer) {
                root.speakText(answer)
            }
            if (!root.open) notifyProc.running = true
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.busy && root.isThinkingBubble
        onTriggered: root.generationSeconds += 1
    }

    Timer {
        id: thinkingDotsTimer
        interval: 320
        repeat: true
        running: root.isThinkingBubble
        onTriggered: root.dotsPhase = (root.dotsPhase + 1) % 3
    }

    Timer {
        id: streamTimer
        interval: 18
        repeat: true
        running: root.isStreamingText
        onTriggered: {
            const total = root.streamingFullText.length
            if (total === 0 || root.streamingIndex >= total) {
                root.finishStreamingImmediately()
                return
            }
            // Avança em pequenos pedaços (estilo tokens sendo cuspidos)
            const step = Math.max(2, Math.min(7, Math.ceil(total / 110)))
            let nextIdx = Math.min(total, root.streamingIndex + step)
            // Tenta alinhar no próximo espaço próximo para parecer fluxo natural de tokens
            while (nextIdx < total && nextIdx < root.streamingIndex + step + 3 && root.streamingFullText[nextIdx - 1] !== " " && root.streamingFullText[nextIdx - 1] !== "\n") {
                nextIdx++
            }
            root.streamingIndex = nextIdx
            root.streamingVisibleText = root.streamingFullText.slice(0, nextIdx)
            if (nextIdx >= total) {
                root.finishStreamingImmediately()
            }
        }
    }

    Process {
        id: notifyProc
        command: ["/usr/bin/notify-send", "Bulldoze AI", "Sua resposta está pronta."]
        stdout: SplitParser { }
        stderr: SplitParser { }
    }

    width: 680
    height: 520
    visible: open && active
    opacity: open ? 1 : 0
    enabled: open
    Behavior on opacity { NumberAnimation { duration: root.theme.animDurationNormal; easing.type: Easing.OutCubic } }

    LiquidGlass {
        anchors.fill: parent
        radius: root.theme.radiusIsland
        fillColor: root.theme.glassFillDark
        shadowEnabled: true
        visible: root.showBackground
    }

    Item {
        anchors.fill: parent
        anchors.margins: root.theme.contentInset
        clip: true

        // 1. Header Row (32px) com Marca, Workspaces e Controles
        Item {
            id: headerRow
            width: parent.width
            height: 32
            anchors.top: parent.top

            // Esquerda: Marca e Ícone Bulldoze AI com Badge de Agente
            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Text {
                    text: "󰚩"
                    color: root.theme.accent
                    font.pixelSize: root.theme.iconSizeMd
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "Bulldoze AI"
                    color: root.theme.textStrong
                    font.pixelSize: root.theme.fontSizeLg
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    height: 16
                    width: agentBadgeText.implicitWidth + 8
                    radius: 4
                    color: root.theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        id: agentBadgeText
                        anchors.centerIn: parent
                        text: "AGENTE"
                        color: "#000000"
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }
            }

            // Centro: Pílulas de Alternância de Workspaces integradas
            WorkspacePills {
                id: chatWorkspacePills
                anchors.centerIn: parent
                activateWorkspace: workspaceId => {
                    if (root.activateWorkspace) {
                        root.activateWorkspace(workspaceId)
                    }
                }
            }

            // Direita: Botão Novo Chat / Limpar Contexto, Status e Fechar
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.theme.spacingSm

                // Botão de Nova Conversa / Reset de Contexto
                Rectangle {
                    height: 24
                    width: newChatContent.implicitWidth + 16
                    radius: root.theme.radiusPill
                    color: newChatMouse.containsMouse ? root.theme.hoverFill : root.theme.itemFill
                    border.width: 1
                    border.color: newChatMouse.containsMouse ? root.theme.glassBorderStrong : root.theme.glassBorderSubtle
                    anchors.verticalCenter: parent.verticalCenter
                    scale: newChatMouse.pressed ? 0.92 : (newChatMouse.containsMouse ? 1.05 : 1.0)

                    Behavior on scale { NumberAnimation { duration: root.theme.animDurationFast; easing.type: root.reduceMotion ? Easing.Linear : Easing.OutBack } }
                    Behavior on color { ColorAnimation { duration: root.theme.animDurationFast } }

                    Row {
                        id: newChatContent
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            text: ""
                            font.pixelSize: 11
                            color: newChatMouse.containsMouse ? root.theme.textStrong : root.theme.textMedium
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Novo"
                            font.pixelSize: root.theme.fontSizeXs
                            font.weight: Font.Medium
                            color: newChatMouse.containsMouse ? root.theme.textStrong : root.theme.textMedium
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: newChatMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.resetConversation()
                    }
                }

                // Indicador de status (com aviso visual de gravação / transcrição)
                Text {
                    text: root.isRecording
                        ? "● gravando voz…"
                        : (root.isTranscribing
                            ? "transcrevendo fala…"
                            : (root.busy ? ("investigando · " + root.generationSeconds + "s") : (root.approving ? "executando ação…" : "19 ferramentas locais")))
                    color: root.isRecording ? "#FFFF4444" : root.theme.textMuted
                    font.pixelSize: root.theme.fontSizeXs
                    font.weight: root.isRecording ? Font.DemiBold : Font.Normal
                    anchors.verticalCenter: parent.verticalCenter
                }

                ToolButton {
                    text: "×"
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: root.closeRequested()
                    contentItem: Text {
                        text: parent.text
                        color: root.theme.textMedium
                        font.pixelSize: 20
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: null
                }
            }
        }

        // 2. Lista de Mensagens do Chat / Agente
        ListView {
            id: messages
            anchors.top: headerRow.bottom
            anchors.topMargin: 10
            anchors.bottom: inputRow.top
            anchors.bottomMargin: 10
            anchors.left: parent.left
            anchors.right: parent.right
            clip: true
            spacing: 6
            model: root.conversation
            delegate: Item {
                id: messageItem
                required property var modelData
                required property int index
                property bool traceExpanded: false
                property bool detailExpanded: false
                width: messages.width
                height: bubble.height + 4

                readonly property string rawDisplayContent: (modelData.isLiveBubble && root.isStreamingText)
                    ? root.streamingVisibleText
                    : (modelData.content || "")

                // Detecta mensagens antigas de erro/sucesso salvas na sessão para exibi-las no novo card compacto
                readonly property var effectiveStatusCard: {
                    if (modelData.statusCard) return modelData.statusCard
                    let c = (modelData.content || "").trim()
                    if (c.startsWith("❌ **Não foi possível concluir")) {
                        let parts = c.split("```")
                        let det = parts.length >= 2 ? root.cleanExecutorOutput(parts[1]) : ""
                        return {
                            kind: "error",
                            title: "Não foi possível concluir a ação",
                            subtitle: "",
                            detail: det
                        }
                    }
                    if (c.startsWith("⚠️ [Voz")) {
                        return {
                            kind: "warning",
                            title: "Aviso de voz",
                            subtitle: "",
                            detail: c.replace(/^⚠️\s*\[[^\]]+\]\s*/, "")
                        }
                    }
                    return null
                }

                readonly property bool hasMainText: {
                    if (bubble.isLiveThinking) return false
                    if (modelData.statusCard && !rawDisplayContent.trim()) return false
                    let c = rawDisplayContent.trim()
                    if (c.startsWith("❌ **Não foi possível concluir") || c.startsWith("⚠️ [Voz")) return false
                    return c.length > 0
                }

                Rectangle {
                    id: bubble
                    readonly property bool isLiveThinking: Boolean(modelData.isLiveBubble && root.isThinkingBubble)
                    readonly property bool isMultiLineOrRich: messageItem.rawDisplayContent.indexOf("\n") !== -1 || messageItem.rawDisplayContent.length > 75
                    readonly property bool hasCards: Boolean(
                        messageItem.effectiveStatusCard ||
                        modelData.pendingAction ||
                        modelData.elevationAdvice ||
                        messageItem.traceExpanded ||
                        isMultiLineOrRich
                    )
                    width: modelData.role === "user"
                        ? Math.min(Math.round(messages.width * 0.78), Math.max(64, userTextMetrics.width + 26))
                        : (isLiveThinking
                            ? Math.min(Math.round(messages.width * 0.82), Math.max(210, thinkingStatusText.implicitWidth + 64))
                            : (hasCards
                                ? Math.round(messages.width * 0.86)
                                : Math.min(Math.round(messages.width * 0.86), Math.max(210, assistantTextMetrics.width + 36))))
                    height: modelData.role === "user"
                        ? userText.implicitHeight + 16
                        : assistantCol.implicitHeight + 18
                    x: modelData.role === "user" ? parent.width - width : 0
                    radius: 13
                    color: modelData.role === "user" ? root.theme.hoverFill : root.theme.itemFill
                    border.width: 1
                    border.color: messageItem.effectiveStatusCard && messageItem.effectiveStatusCard.kind === "error"
                        ? "#4DEF4444"
                        : (modelData.pendingAction ? "#66E5A00D" : root.theme.glassBorderSubtle)

                    TextMetrics {
                        id: userTextMetrics
                        font.pixelSize: root.theme.fontSizeSm
                        text: modelData.content || ""
                    }

                    TextMetrics {
                        id: assistantTextMetrics
                        font.pixelSize: root.theme.fontSizeSm
                        text: messageItem.rawDisplayContent
                    }

                    // 1. User Message Layout
                    Text {
                        id: userText
                        visible: modelData.role === "user"
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        anchors.topMargin: 8
                        anchors.bottomMargin: 8
                        text: modelData.content || ""
                        color: root.theme.textStrong
                        font.pixelSize: root.theme.fontSizeSm
                        lineHeight: 1.2
                        wrapMode: Text.Wrap
                    }

                    // 2. Assistant Agent Layout
                    Column {
                        id: assistantCol
                        visible: modelData.role !== "user"
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 9
                        spacing: 6

                        // Header compacto do Agente (Ícone, Nome, Duração, Trilha)
                        Row {
                            width: parent.width
                            spacing: 6

                            Text {
                                text: "󰚩"
                                color: root.theme.accent
                                font.pixelSize: 11
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Bulldoze"
                                font.weight: Font.DemiBold
                                font.pixelSize: root.theme.fontSizeXs
                                color: root.theme.textMuted
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Rectangle {
                                visible: (modelData.durationMs || 0) > 0
                                height: 15
                                width: durationText.implicitWidth + 8
                                radius: 7
                                color: root.theme.glassFillDark
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    id: durationText
                                    anchors.centerIn: parent
                                    text: ((modelData.durationMs || 0) / 1000).toFixed(1) + "s"
                                    font.pixelSize: 9
                                    color: root.theme.textSubtle
                                }
                            }

                            Rectangle {
                                visible: Boolean(modelData.steps && modelData.steps.length > 0 && modelData.steps.some(s => s.tool_called))
                                height: 16
                                width: traceBtnRow.implicitWidth + 10
                                radius: root.theme.radiusPill
                                color: traceMouse.containsMouse ? root.theme.hoverFill : root.theme.glassFillDark
                                border.width: 1
                                border.color: root.theme.glassBorderSubtle
                                anchors.verticalCenter: parent.verticalCenter
                                scale: traceMouse.pressed ? 0.95 : 1.0

                                Row {
                                    id: traceBtnRow
                                    anchors.centerIn: parent
                                    spacing: 3
                                    Text {
                                        text: messageItem.traceExpanded
                                            ? "▴ ocultar passos"
                                            : ("▾ " + (modelData.steps ? modelData.steps.filter(s => s.tool_called).length : 0) + (modelData.steps && modelData.steps.filter(s => s.tool_called).length === 1 ? " passo" : " passos"))
                                        font.pixelSize: 9
                                        color: root.theme.textMuted
                                    }
                                }

                                MouseArea {
                                    id: traceMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: messageItem.traceExpanded = !messageItem.traceExpanded
                                }
                            }
                        }

                        // Trilha de Raciocínio Compacta (Expandida sob demanda)
                        Rectangle {
                            visible: Boolean(messageItem.traceExpanded && modelData.steps && modelData.steps.length > 0)
                            width: parent.width
                            height: traceCol.implicitHeight + 12
                            radius: 7
                            color: root.theme.glassFillDark
                            border.width: 1
                            border.color: root.theme.glassBorderSubtle

                            Column {
                                id: traceCol
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 5
                                Repeater {
                                    model: modelData.steps || []
                                    delegate: Column {
                                        width: traceCol.width
                                        spacing: 1
                                        visible: modelData.tool_called !== null && modelData.tool_called !== undefined

                                        Row {
                                            spacing: 5
                                            Text {
                                                text: "#" + (modelData.step_number || (index + 1)) + " " + (modelData.tool_called || "")
                                                font.pixelSize: 9
                                                font.bold: true
                                                font.family: "monospace"
                                                color: modelData.status === "failed" ? "#FFFF6B6B" : root.theme.textStrong
                                            }
                                            Text {
                                                text: modelData.intent ? ("· " + modelData.intent) : ""
                                                font.pixelSize: 9
                                                color: root.theme.textMuted
                                                elide: Text.ElideRight
                                                width: Math.max(40, traceCol.width - 110)
                                            }
                                        }
                                        Text {
                                            visible: modelData.observation_summary !== null && modelData.observation_summary !== undefined
                                            text: (modelData.observation_summary ? modelData.observation_summary.slice(0, 140).replace(/\n/g, " ") : "")
                                            font.pixelSize: 9
                                            font.family: "monospace"
                                            color: root.theme.textSubtle
                                            elide: Text.ElideRight
                                            width: parent.width
                                        }
                                    }
                                }
                            }
                        }

                        // Indicador visual de pensamento / passo atual
                        Row {
                            id: thinkingRow
                            visible: bubble.isLiveThinking
                            spacing: 6
                            height: 20

                            Row {
                                spacing: 4
                                anchors.verticalCenter: parent.verticalCenter
                                Repeater {
                                    model: 3
                                    Rectangle {
                                        required property int index
                                        width: 5
                                        height: 5
                                        radius: 2.5
                                        color: root.theme.accent
                                        opacity: root.dotsPhase === index ? 1.0 : 0.3
                                        scale: root.dotsPhase === index ? 1.2 : 0.85
                                        Behavior on opacity { NumberAnimation { duration: 220 } }
                                        Behavior on scale { NumberAnimation { duration: 220; easing.type: root.reduceMotion ? Easing.Linear : Easing.OutBack } }
                                    }
                                }
                            }

                            Text {
                                id: thinkingStatusText
                                anchors.verticalCenter: parent.verticalCenter
                                text: (root.liveStepText !== "" ? root.liveStepText : ("pensando" + ".".repeat((root.dotsPhase % 3) + 1))) + (root.generationSeconds > 0 ? " (" + root.generationSeconds + "s)" : "")
                                font.pixelSize: root.theme.fontSizeXs
                                color: root.theme.textMuted
                            }
                        }

                        // Conteúdo Principal da Resposta (RichText compacto e bem tipografado)
                        TextEdit {
                            id: responseTextEdit
                            visible: messageItem.hasMainText
                            width: parent.width
                            text: root.formatMessageHtml(messageItem.rawDisplayContent)
                            textFormat: TextEdit.RichText
                            readOnly: true
                            selectByMouse: true
                            wrapMode: TextEdit.Wrap
                            color: root.theme.textMedium
                            font.pixelSize: root.theme.fontSizeSm
                            onImplicitHeightChanged: {
                                if (modelData.isLiveBubble && root.isStreamingText) {
                                    messages.positionViewAtEnd()
                                }
                            }
                        }

                        // Card Compacto de Status / Erro / Execução
                        Rectangle {
                            id: statusCardRect
                            visible: Boolean(messageItem.effectiveStatusCard !== null)
                            readonly property string cardKind: messageItem.effectiveStatusCard ? (messageItem.effectiveStatusCard.kind || "info") : "info"
                            readonly property string rawDetail: messageItem.effectiveStatusCard && messageItem.effectiveStatusCard.detail ? String(messageItem.effectiveStatusCard.detail).trim() : ""
                            readonly property bool hasLongDetail: rawDetail.split("\n").length > 2 || rawDetail.length > 140
                            readonly property string compactDetail: {
                                if (!rawDetail) return ""
                                if (messageItem.detailExpanded || !hasLongDetail) return rawDetail
                                let lines = rawDetail.split("\n")
                                let preview = lines.slice(0, 2).join("\n")
                                return preview.length > 140 ? (preview.slice(0, 140) + "…") : preview
                            }
                            width: parent.width
                            height: statusCardCol.implicitHeight + 14
                            radius: 8
                            color: cardKind === "error"
                                ? "#1FEF4444"
                                : (cardKind === "success"
                                    ? "#1A22C55E"
                                    : (cardKind === "warning" ? "#1FE5A00D" : root.theme.glassFillDark))
                            border.width: 1
                            border.color: cardKind === "error"
                                ? "#59EF4444"
                                : (cardKind === "success"
                                    ? "#4D22C55E"
                                    : (cardKind === "warning" ? "#59E5A00D" : root.theme.glassBorderSubtle))

                            Column {
                                id: statusCardCol
                                anchors.fill: parent
                                anchors.margins: 7
                                spacing: 4

                                Row {
                                    width: parent.width
                                    spacing: 6

                                    Rectangle {
                                        width: 16
                                        height: 16
                                        radius: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: statusCardRect.cardKind === "error"
                                            ? "#33EF4444"
                                            : (statusCardRect.cardKind === "success"
                                                ? "#3322C55E"
                                                : (statusCardRect.cardKind === "warning" ? "#33E5A00D" : "#26FFFFFF"))
                                        Text {
                                            anchors.centerIn: parent
                                            text: statusCardRect.cardKind === "error"
                                                ? "✕"
                                                : (statusCardRect.cardKind === "success"
                                                    ? "✓"
                                                    : (statusCardRect.cardKind === "warning" ? "!" : "i"))
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: statusCardRect.cardKind === "error"
                                                ? "#FFFF7B7B"
                                                : (statusCardRect.cardKind === "success"
                                                    ? "#FF4ADE80"
                                                    : (statusCardRect.cardKind === "warning" ? "#FFFBBF24" : root.theme.textStrong))
                                        }
                                    }

                                    Text {
                                        text: messageItem.effectiveStatusCard ? (messageItem.effectiveStatusCard.title || "") : ""
                                        font.pixelSize: root.theme.fontSizeXs
                                        font.weight: Font.DemiBold
                                        color: root.theme.textStrong
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Rectangle {
                                        visible: statusCardRect.hasLongDetail
                                        height: 16
                                        width: toggleDetText.implicitWidth + 10
                                        radius: 8
                                        color: toggleDetMouse.containsMouse ? root.theme.hoverFill : root.theme.glassFillDark
                                        anchors.verticalCenter: parent.verticalCenter
                                        Text {
                                            id: toggleDetText
                                            anchors.centerIn: parent
                                            text: messageItem.detailExpanded ? "Ocultar" : "Ver detalhe"
                                            font.pixelSize: 9
                                            color: root.theme.textMuted
                                        }
                                        MouseArea {
                                            id: toggleDetMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: messageItem.detailExpanded = !messageItem.detailExpanded
                                        }
                                    }
                                }

                                Text {
                                    visible: Boolean(messageItem.effectiveStatusCard && messageItem.effectiveStatusCard.subtitle)
                                    width: parent.width
                                    text: messageItem.effectiveStatusCard ? (messageItem.effectiveStatusCard.subtitle || "") : ""
                                    font.pixelSize: 10
                                    color: root.theme.textMuted
                                    wrapMode: Text.Wrap
                                }

                                Rectangle {
                                    visible: statusCardRect.compactDetail !== ""
                                    width: parent.width
                                    height: statusDetailText.implicitHeight + 8
                                    radius: 5
                                    color: "#29000000"
                                    border.width: 1
                                    border.color: "#14FFFFFF"

                                    Text {
                                        id: statusDetailText
                                        anchors.fill: parent
                                        anchors.margins: 4
                                        text: statusCardRect.compactDetail
                                        font.family: "monospace"
                                        font.pixelSize: 10
                                        color: statusCardRect.cardKind === "error" ? "#FFFCA5A5" : root.theme.textMedium
                                        wrapMode: Text.WrapAnywhere
                                    }
                                }
                            }
                        }

                        // Card de Proposta de Ação (Aprovação / Recusa Interativa + Preview Compacto)
                        Rectangle {
                            visible: Boolean(modelData.pendingAction !== null && modelData.pendingAction !== undefined)
                            width: parent.width
                            height: proposalCol.implicitHeight + 14
                            radius: 8
                            color: "#1FE5A00D"
                            border.width: 1
                            border.color: "#73E5A00D"

                            Column {
                                id: proposalCol
                                anchors.fill: parent
                                anchors.margins: 7
                                spacing: 5

                                Row {
                                    spacing: 5
                                    Text { text: "⚡"; font.pixelSize: 11; color: "#FFE5A00D"; anchors.verticalCenter: parent.verticalCenter }
                                    Text {
                                        text: "Confirmação Necessária"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: root.theme.fontSizeXs
                                        color: root.theme.textStrong
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        visible: Boolean(modelData.pendingAction && modelData.pendingAction.target)
                                        text: modelData.pendingAction ? ("· " + modelData.pendingAction.target) : ""
                                        font.pixelSize: 10
                                        color: root.theme.textMuted
                                        elide: Text.ElideRight
                                        width: Math.max(60, proposalCol.width - 165)
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                Text {
                                    visible: Boolean(modelData.pendingAction && modelData.pendingAction.expected_effects)
                                    width: parent.width
                                    text: modelData.pendingAction ? modelData.pendingAction.expected_effects : ""
                                    font.pixelSize: 10
                                    color: root.theme.textMedium
                                    wrapMode: Text.Wrap
                                }

                                // Caixa de Preview de Comando ou Diff (Compacta)
                                Rectangle {
                                    visible: Boolean(modelData.pendingAction && modelData.pendingAction.action)
                                    width: parent.width
                                    height: cmdPreviewText.implicitHeight + 10
                                    radius: 5
                                    color: "#29000000"
                                    border.width: 1
                                    border.color: root.theme.glassBorderSubtle

                                    Text {
                                        id: cmdPreviewText
                                        anchors.fill: parent
                                        anchors.margins: 5
                                        font.family: "monospace"
                                        font.pixelSize: 10
                                        color: "#E2E8F0"
                                        wrapMode: Text.WrapAnywhere
                                        maximumLineCount: 6
                                        elide: Text.ElideRight
                                        text: {
                                            if (!modelData.pendingAction || !modelData.pendingAction.action) return ""
                                            let act = modelData.pendingAction.action
                                            if (act.executable) {
                                                return "$ " + act.executable + " " + (act.args ? act.args.join(" ") : "")
                                            }
                                            if (act.diff_preview) {
                                                return act.diff_preview
                                            }
                                            if (act.service_name) {
                                                return "$ systemctl --user " + (act.operation || "restart") + " " + act.service_name
                                            }
                                            return JSON.stringify(act)
                                        }
                                    }
                                }

                                Row {
                                    spacing: 6
                                    Rectangle {
                                        height: 24
                                        width: approveBtnText.implicitWidth + 18
                                        radius: root.theme.radiusPill
                                        color: approveMouse.containsMouse ? "#CC22C55E" : "#9922C55E"
                                        Text {
                                            id: approveBtnText
                                            anchors.centerIn: parent
                                            text: root.approving ? "Executando…" : "✓ Aprovar"
                                            font.pixelSize: 10
                                            font.weight: Font.DemiBold
                                            color: "#FFFFFF"
                                        }
                                        MouseArea {
                                            id: approveMouse
                                            anchors.fill: parent
                                            enabled: !root.approving && !root.rejecting
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (modelData.pendingAction) {
                                                    root.approveAction(modelData.pendingAction.id, modelData.pendingAction.approval_phrase)
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        height: 24
                                        width: rejectBtnText.implicitWidth + 16
                                        radius: root.theme.radiusPill
                                        color: rejectMouse.containsMouse ? "#B3EF4444" : "#40EF4444"
                                        border.width: 1
                                        border.color: "#80EF4444"
                                        Text {
                                            id: rejectBtnText
                                            anchors.centerIn: parent
                                            text: root.rejecting ? "Recusando…" : "✕ Recusar"
                                            font.pixelSize: 10
                                            font.weight: Font.Medium
                                            color: "#FFFFFF"
                                        }
                                        MouseArea {
                                            id: rejectMouse
                                            anchors.fill: parent
                                            enabled: !root.approving && !root.rejecting
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (modelData.pendingAction) {
                                                    root.rejectAction(modelData.pendingAction.id)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Banner de Aviso de Elevação (Root / sudo)
                        Rectangle {
                            visible: Boolean(modelData.elevationAdvice !== null && modelData.elevationAdvice !== undefined && modelData.elevationAdvice !== "")
                            width: parent.width
                            height: adviceCol.implicitHeight + 12
                            radius: 7
                            color: "#1FEF4444"
                            border.width: 1
                            border.color: "#59EF4444"

                            Column {
                                id: adviceCol
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 3
                                Text {
                                    text: "🔒 Requer privilégios de administrador (sudo)"
                                    font.weight: Font.DemiBold
                                    font.pixelSize: 10
                                    color: "#FFFF9999"
                                }
                                Text {
                                    width: parent.width
                                    text: modelData.elevationAdvice || ""
                                    font.pixelSize: 10
                                    font.family: "monospace"
                                    color: root.theme.textMedium
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                }
            }
            onCountChanged: Qt.callLater(() => positionViewAtEnd())
        }

        // 3. Linha de Entrada de Mensagem, Microfone e Ação (Enviar / Parar)
        Row {
            id: inputRow
            anchors.bottom: bottomVoiceBar.top
            anchors.bottomMargin: 8
            width: parent.width
            height: 44
            spacing: root.theme.spacingSm

            Rectangle {
                width: parent.width - actionButton.width - micButton.width - parent.spacing * 2
                height: parent.height
                radius: root.theme.radiusPill
                color: root.theme.itemFill
                border.width: 1
                border.color: root.theme.glassBorderSubtle

                TextInput {
                    id: input
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.theme.textStrong
                    selectedTextColor: root.theme.textStrong
                    selectionColor: root.theme.activeFill
                    font.pixelSize: root.theme.fontSizeMd
                    clip: true
                    focus: root.open
                    enabled: !root.busy && !root.isRecording && !root.isTranscribing
                    onAccepted: root.sendMessage()
                    Keys.onEscapePressed: root.closeRequested()

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: root.isRecording
                            ? "Gravando áudio… solte o botão para transcrever"
                            : (root.isTranscribing
                                ? "Transcrevendo fala com Whisper local…"
                                : (root.busy
                                    ? "Aguardando resposta do Bulldoze…"
                                    : "Converse com o Bulldoze ou peça para abrir um app/jogo…"))
                        color: root.isRecording ? "#FFFF6B6B" : root.theme.textSubtle
                        font.pixelSize: root.theme.fontSizeMd
                        visible: !input.text && !input.activeFocus
                    }
                }
            }

            // Botão Microfone Push-to-Talk (Fase 11)
            Rectangle {
                id: micButton
                width: 44
                height: 44
                radius: root.theme.radiusPill
                enabled: root.voiceSupported && !root.busy && !root.isTranscribing
                opacity: root.voiceSupported ? 1.0 : 0.35
                color: root.isRecording
                    ? (micMouse.containsMouse ? "#B3E03131" : "#80E03131")
                    : (micMouse.containsMouse && enabled ? root.theme.hoverFill : root.theme.itemFill)
                border.width: 1
                border.color: root.isRecording
                    ? "#FFFF4444"
                    : (micMouse.containsMouse && enabled ? root.theme.glassBorderStrong : root.theme.glassBorderSubtle)
                scale: root.isRecording ? 1.10 : (micMouse.pressed && enabled ? 0.90 : (micMouse.containsMouse && enabled ? 1.06 : 1.0))

                Behavior on color { ColorAnimation { duration: root.theme.animDurationFast } }
                Behavior on border.color { ColorAnimation { duration: root.theme.animDurationFast } }
                Behavior on scale { NumberAnimation { duration: root.theme.animDurationFast; easing.type: root.reduceMotion ? Easing.Linear : Easing.OutBack } }

                Text {
                    id: micIcon
                    anchors.centerIn: parent
                    text: root.isTranscribing ? "󰑐" : ""
                    color: root.isRecording
                        ? "#FFFFFFFF"
                        : (micButton.enabled ? (micMouse.containsMouse ? root.theme.textStrong : root.theme.textMedium) : root.theme.textSubtle)
                    font.pixelSize: 16
                    renderType: Text.NativeRendering
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                MouseArea {
                    id: micMouse
                    anchors.fill: parent
                    hoverEnabled: micButton.enabled
                    cursorShape: micButton.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    preventStealing: true

                    onPressed: {
                        if (!micButton.enabled) return
                        root.startRecording()
                    }

                    onReleased: {
                        if (root.isRecording) {
                            root.stopRecordingAndTranscribe()
                        }
                    }

                    onCanceled: {
                        if (root.isRecording) {
                            root.cancelRecording()
                        }
                    }
                }
            }

            // Botão Enviar / Parar
            Rectangle {
                id: actionButton
                width: 44
                height: 44
                radius: root.theme.radiusPill
                color: root.busy
                    ? (actionMouse.containsMouse ? "#80FF4444" : "#59FF4444")
                    : (actionButton.enabled
                        ? (actionMouse.containsMouse ? root.theme.activeFill : root.theme.hoverFill)
                        : root.theme.itemFill)
                border.width: 1
                border.color: root.busy
                    ? "#FFFF4444"
                    : (actionButton.enabled
                        ? (actionMouse.containsMouse ? root.theme.glassBorderStrong : root.theme.glassBorderSubtle)
                        : "transparent")
                scale: actionMouse.pressed && actionButton.enabled ? 0.90 : (actionMouse.containsMouse && actionButton.enabled ? 1.06 : 1.0)

                readonly property bool enabled: (root.busy || input.text.trim().length > 0) && !root.isRecording && !root.isTranscribing

                Behavior on color { ColorAnimation { duration: root.theme.animDurationFast } }
                Behavior on border.color { ColorAnimation { duration: root.theme.animDurationFast } }
                Behavior on scale { NumberAnimation { duration: root.theme.animDurationFast; easing.type: root.reduceMotion ? Easing.Linear : Easing.OutBack } }

                Text {
                    id: actionIcon
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: root.busy ? 0 : -2
                    anchors.verticalCenterOffset: root.busy ? 0 : 0
                    text: root.busy ? "■" : ""
                    color: root.busy
                        ? "#FFFFFFFF"
                        : (actionButton.enabled ? root.theme.textStrong : root.theme.textSubtle)
                    font.pixelSize: root.busy ? 14 : 17
                    renderType: Text.NativeRendering
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                MouseArea {
                    id: actionMouse
                    anchors.fill: parent
                    hoverEnabled: actionButton.enabled
                    cursorShape: actionButton.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (!actionButton.enabled) return
                        if (root.busy) {
                            root.stopMessage()
                        } else {
                            root.sendMessage()
                        }
                    }
                }
            }
        }

        // 4. Barra Inferior Centralizada: Modo Speak (estilo Gemini / ChatGPT) + Seletor/Teste de Voz
        Row {
            id: bottomVoiceBar
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            height: 26
            spacing: 10

            // Botão Modo Speak Centralizado
            Rectangle {
                height: 26
                width: speakModeContent.implicitWidth + 20
                radius: root.theme.radiusPill
                color: root.speaking
                    ? "#40E5A00D"
                    : (root.speakMode
                        ? (speakModeMouse.containsMouse ? root.theme.activeFill : root.theme.hoverFill)
                        : (speakModeMouse.containsMouse ? root.theme.hoverFill : root.theme.itemFill))
                border.width: 1
                border.color: root.speaking
                    ? "#FFE5A00D"
                    : (root.speakMode ? root.theme.accent : root.theme.glassBorderSubtle)
                scale: speakModeMouse.pressed ? 0.94 : (speakModeMouse.containsMouse ? 1.04 : 1.0)

                Behavior on scale { NumberAnimation { duration: root.theme.animDurationFast; easing.type: root.reduceMotion ? Easing.Linear : Easing.OutBack } }
                Behavior on color { ColorAnimation { duration: root.theme.animDurationFast } }

                Row {
                    id: speakModeContent
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        text: root.speaking ? "⏹" : (root.speakMode ? "󰕾" : "󰖁")
                        font.pixelSize: 12
                        color: root.speaking ? "#FFE5A00D" : (root.speakMode ? root.theme.accent : root.theme.textMuted)
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: root.speaking ? "Falando… (Parar)" : (root.speakMode ? "Modo Speak: ON" : "Modo Speak: OFF")
                        font.pixelSize: root.theme.fontSizeXs
                        font.weight: root.speakMode || root.speaking ? Font.DemiBold : Font.Medium
                        color: root.speaking ? "#FFE5A00D" : (root.speakMode ? root.theme.textStrong : root.theme.textMuted)
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: speakModeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.speaking) {
                            root.stopSpeaking()
                        } else {
                            root.speakMode = !root.speakMode
                        }
                    }
                }
            }

            // Botão Seletor + Teste de Voz (troca entre Jeff, Cadu, Faber, Edresson e toca amostra)
            Rectangle {
                height: 26
                width: voicePickerContent.implicitWidth + 18
                radius: root.theme.radiusPill
                color: voicePickerMouse.containsMouse ? root.theme.hoverFill : root.theme.itemFill
                border.width: 1
                border.color: voicePickerMouse.containsMouse ? root.theme.glassBorderStrong : root.theme.glassBorderSubtle
                scale: voicePickerMouse.pressed ? 0.94 : (voicePickerMouse.containsMouse ? 1.04 : 1.0)

                Behavior on scale { NumberAnimation { duration: root.theme.animDurationFast; easing.type: root.reduceMotion ? Easing.Linear : Easing.OutBack } }
                Behavior on color { ColorAnimation { duration: root.theme.animDurationFast } }

                Row {
                    id: voicePickerContent
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        text: "🎧"
                        font.pixelSize: 11
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "Voz: " + (root.voiceLabels[root.availableVoices[root.selectedVoiceIdx]] || "Jeff") + " (Trocar e Ouvir)"
                        font.pixelSize: root.theme.fontSizeXs
                        color: voicePickerMouse.containsMouse ? root.theme.textStrong : root.theme.textMedium
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: voicePickerMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cycleAndPreviewVoice()
                }
            }
        }
    }
}
