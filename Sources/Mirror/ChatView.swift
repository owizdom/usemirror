import SwiftUI
import AppKit

struct ChatView: View {
    @ObservedObject private var store = ChatStore.shared
    @ObservedObject private var sessionStore = SessionStore.shared
    @ObservedObject private var voice = VoiceRecorder.shared
    @ObservedObject private var context = ContextDetector.shared
    @ObservedObject private var license = LicenseManager.shared

    @State private var inputText: String = ""
    @FocusState private var isInputFocused: Bool

    private var visibleSessions: [ChatSession] {
        if license.isPro {
            return Array(sessionStore.sessions.prefix(50))
        } else {
            return Array(sessionStore.sessions.prefix(LicenseManager.FreeLimit.maxSessions))
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.4)
            messagesView
            Divider().opacity(0.4)
            inputBar
        }
        .background(.ultraThinMaterial)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(headerStatusColor)
                .frame(width: 7, height: 7)
            Text("mirror")
                .font(.system(size: 13, weight: .semibold))
            Text("· \(store.currentModel.displayName)")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
            if context.current.isAIReady {
                Text("· \(context.current.rawValue)")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
            Spacer()

            historyMenu
            settingsMenu
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var headerStatusColor: Color {
        if store.isStreaming { return .green }
        if context.current.isAIReady { return Color.accentColor }
        return Color.secondary.opacity(0.4)
    }

    private var historyMenu: some View {
        Menu {
            Button {
                store.newChat()
            } label: {
                Label("new chat", systemImage: "plus")
            }
            Divider()
            if visibleSessions.isEmpty {
                Text("no past chats")
            } else {
                ForEach(visibleSessions) { session in
                    Button(session.title) {
                        store.loadSession(session)
                    }
                }
                Divider()
                if !license.isPro && sessionStore.sessions.count > LicenseManager.FreeLimit.maxSessions {
                    Button("upgrade for unlimited history (\(sessionStore.sessions.count) total)") {
                        LicenseWindowController.shared.show()
                    }
                }
                Button("clear all history") {
                    sessionStore.clearAll()
                }
            }
        } label: {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    private var settingsMenu: some View {
        Menu {
            Section {
                ForEach(AnthropicModel.allCases) { model in
                    Button(store.currentModel == model ? "✓  \(model.displayName)" : "    \(model.displayName)") {
                        store.setModel(model)
                    }
                }
            }
            Divider()
            Button(license.isPro ? "✦ mirror pro" : "upgrade to pro…") {
                LicenseWindowController.shared.show()
            }
            Divider()
            Button("clear current chat") {
                store.clear()
            }
            Button("change api key…") {
                KeychainHelper.deleteAPIKey()
                UserDefaults.standard.set(false, forKey: "mirror.didOnboard")
                OnboardingWindowController.shared.show {}
            }
            Divider()
            Button("quit mirror") {
                NSApplication.shared.terminate(nil)
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    // MARK: - Messages

    @ViewBuilder
    private var messagesView: some View {
        if store.messages.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "eye")
                    .font(.system(size: 32, weight: .light))
                    .foregroundStyle(.tertiary)
                VStack(spacing: 4) {
                    Text("ask anything about what's on your screen")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Text("mirror sees what you see")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(store.messages) { message in
                            MessageBubble(message: message)
                                .id(message.id)
                        }
                        if let error = store.error {
                            Text(error)
                                .font(.system(size: 11))
                                .foregroundStyle(.red)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.red.opacity(0.08))
                                )
                        }
                        Color.clear.frame(height: 1).id("bottom")
                    }
                    .padding(12)
                }
                .onChange(of: store.messages.count) { _, _ in
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
                .onChange(of: store.messages.last?.text) { _, _ in
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
        }
    }

    // MARK: - Input

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            micButton

            TextField(voice.isRecording ? "listening…" : "ask anything…", text: $inputText, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .lineLimit(1...5)
                .focused($isInputFocused)
                .onSubmit {
                    sendMessage()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(.gray.opacity(0.10))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(voice.isRecording ? Color.red.opacity(0.6) : .gray.opacity(0.18), lineWidth: voice.isRecording ? 1.0 : 0.5)
                )

            Button {
                sendMessage()
            } label: {
                Image(systemName: store.isStreaming ? "stop.circle.fill" : "arrow.up.circle.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(canSend ? Color.accentColor : Color.secondary.opacity(0.4))
            }
            .buttonStyle(.plain)
            .disabled(!canSend && !store.isStreaming)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                isInputFocused = true
            }
        }
    }

    private var micButton: some View {
        Button {
            toggleVoice()
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: voice.isRecording ? "mic.fill" : "mic")
                    .font(.system(size: 16))
                    .foregroundStyle(voice.isRecording ? .red : .secondary)
                    .frame(width: 28, height: 28)
                    .background(
                        Circle().fill(voice.isRecording ? Color.red.opacity(0.12) : Color.gray.opacity(0.10))
                    )
                if !license.isPro {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(2)
                        .background(Circle().fill(Color.accentColor))
                        .offset(x: 4, y: -4)
                }
            }
        }
        .buttonStyle(.plain)
        .help(license.isPro ? "voice input" : "voice is a pro feature")
    }

    private func toggleVoice() {
        // Pro gate
        if !license.isPro {
            LicenseWindowController.shared.show()
            return
        }

        if voice.isRecording {
            let final = voice.stopRecording()
            if !final.isEmpty {
                inputText = final
            }
            isInputFocused = true
        } else {
            if !voice.permissionGranted {
                voice.requestPermission { granted in
                    if granted {
                        startRecording()
                    }
                }
            } else {
                startRecording()
            }
        }
    }

    private func startRecording() {
        voice.startRecording { transcript in
            self.inputText = transcript
        }
    }

    private var canSend: Bool {
        !inputText.trimmingCharacters(in: .whitespaces).isEmpty && !store.isStreaming
    }

    private func sendMessage() {
        let text = inputText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, !store.isStreaming else { return }
        if voice.isRecording {
            _ = voice.stopRecording()
        }
        store.send(text: text)
        inputText = ""
    }
}

// MARK: - Message bubbles

struct MessageBubble: View {
    let message: ChatMessage

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if message.role == .user {
                Spacer(minLength: 32)
                userBubble
            } else {
                assistantBubble
                Spacer(minLength: 32)
            }
        }
    }

    private var userBubble: some View {
        VStack(alignment: .trailing, spacing: 6) {
            if let img = message.image {
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxHeight: 90)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(.white.opacity(0.18), lineWidth: 0.5)
                    )
            }
            if !message.text.isEmpty {
                Text(message.text)
                    .font(.system(size: 12.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.accentColor.opacity(0.85))
                    )
                    .foregroundStyle(.white)
                    .textSelection(.enabled)
            }
        }
    }

    private var assistantBubble: some View {
        VStack(alignment: .leading, spacing: 6) {
            MarkdownText(text: message.text.isEmpty && message.isStreaming ? "…" : message.text)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.gray.opacity(0.13))
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
    }
}

// MARK: - Markdown rendering with code blocks

struct MarkdownText: View {
    let text: String

    var body: some View {
        let chunks = parseChunks(text)
        VStack(alignment: .leading, spacing: 8) {
            ForEach(0..<chunks.count, id: \.self) { i in
                renderChunk(chunks[i])
            }
        }
    }

    @ViewBuilder
    private func renderChunk(_ chunk: Chunk) -> some View {
        switch chunk {
        case .text(let str):
            if let attr = try? AttributedString(
                markdown: str,
                options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
            ) {
                Text(attr)
                    .font(.system(size: 12.5))
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(str)
                    .font(.system(size: 12.5))
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .code(let code, let lang):
            VStack(alignment: .leading, spacing: 4) {
                if !lang.isEmpty {
                    Text(lang)
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .textCase(.lowercase)
                }
                Text(code)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.black.opacity(0.30))
            )
        }
    }

    enum Chunk {
        case text(String)
        case code(String, String)
    }

    private func parseChunks(_ text: String) -> [Chunk] {
        var chunks: [Chunk] = []
        var currentText = ""
        var inCode = false
        var currentCode = ""
        var currentLang = ""

        let lines = text.components(separatedBy: "\n")
        for line in lines {
            if line.hasPrefix("```") {
                if inCode {
                    chunks.append(.code(currentCode, currentLang))
                    currentCode = ""
                    currentLang = ""
                    inCode = false
                } else {
                    if !currentText.isEmpty {
                        chunks.append(.text(currentText))
                        currentText = ""
                    }
                    currentLang = String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                    inCode = true
                }
            } else if inCode {
                if currentCode.isEmpty {
                    currentCode = line
                } else {
                    currentCode += "\n" + line
                }
            } else {
                if currentText.isEmpty {
                    currentText = line
                } else {
                    currentText += "\n" + line
                }
            }
        }

        if inCode {
            chunks.append(.code(currentCode, currentLang))
        } else if !currentText.isEmpty {
            chunks.append(.text(currentText))
        }

        return chunks
    }
}
