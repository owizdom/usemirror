import Foundation
import AppKit
import SwiftUI
import Combine

final class ChatStore: ObservableObject {
    static let shared = ChatStore()

    @Published var messages: [ChatMessage] = []
    @Published var currentModel: AnthropicModel
    @Published var isStreaming: Bool = false
    @Published var error: String?
    @Published var currentSessionId: UUID?

    private init() {
        if let saved = UserDefaults.standard.string(forKey: "mirror.model"),
           let model = AnthropicModel(rawValue: saved) {
            self.currentModel = model
        } else {
            self.currentModel = .sonnet
        }
    }

    func setModel(_ model: AnthropicModel) {
        currentModel = model
        UserDefaults.standard.set(model.rawValue, forKey: "mirror.model")
    }

    func newChat() {
        messages.removeAll()
        currentSessionId = nil
        error = nil
    }

    func loadSession(_ session: ChatSession) {
        currentSessionId = session.id
        messages = session.toRuntimeMessages()
        error = nil
        if let model = AnthropicModel(rawValue: session.modelRawValue) {
            currentModel = model
        }
    }

    func send(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard !isStreaming else { return }
        guard let apiKey = KeychainHelper.getAPIKey(), !apiKey.isEmpty else {
            error = "no api key configured. open settings to add one."
            return
        }

        error = nil
        isStreaming = true

        Task {
            // Capture screen
            let capturedImage: NSImage?
            let imageBase64: String?
            do {
                capturedImage = try await ScreenCapture.captureCurrentDisplay()
                imageBase64 = ScreenCapture.encodeAsBase64PNG(capturedImage!)
            } catch let captureError {
                await MainActor.run {
                    self.error = "couldn't capture screen: \(captureError.localizedDescription)"
                    self.isStreaming = false
                }
                return
            }

            await MainActor.run {
                let history = self.messages

                let userMessage = ChatMessage(role: .user, text: trimmed, image: capturedImage)
                self.messages.append(userMessage)

                let assistantMessage = ChatMessage(role: .assistant, text: "", isStreaming: true)
                self.messages.append(assistantMessage)
                let assistantId = assistantMessage.id

                let client = AnthropicClient(apiKey: apiKey, model: self.currentModel)
                client.streamMessage(
                    userText: trimmed,
                    userImageBase64: imageBase64,
                    history: history,
                    onText: { [weak self] textDelta in
                        guard let self = self else { return }
                        if let idx = self.messages.firstIndex(where: { $0.id == assistantId }) {
                            self.messages[idx].text += textDelta
                            self.objectWillChange.send()
                        }
                    },
                    onComplete: { [weak self] result in
                        guard let self = self else { return }
                        if let idx = self.messages.firstIndex(where: { $0.id == assistantId }) {
                            self.messages[idx].isStreaming = false
                        }
                        self.isStreaming = false
                        if case .failure(let err) = result {
                            self.error = err.localizedDescription
                        } else {
                            self.persistCurrentSession()
                        }
                    }
                )
            }
        }
    }

    func clear() {
        messages.removeAll()
        error = nil
    }

    private func persistCurrentSession() {
        guard !messages.isEmpty else { return }

        let sessionId = currentSessionId ?? UUID()
        if currentSessionId == nil {
            currentSessionId = sessionId
        }

        let title = generateTitle()
        let createdAt = SessionStore.shared.session(withId: sessionId)?.createdAt ?? Date()

        let persistedMessages = messages.map { msg -> PersistedMessage in
            var imageData: Data?
            if let img = msg.image,
               let tiff = img.tiffRepresentation,
               let bitmap = NSBitmapImageRep(data: tiff) {
                imageData = bitmap.representation(using: .png, properties: [:])
            }
            return PersistedMessage(
                id: msg.id,
                role: msg.role == .user ? "user" : "assistant",
                text: msg.text,
                imageData: imageData,
                timestamp: msg.timestamp
            )
        }

        let session = ChatSession(
            id: sessionId,
            title: title,
            createdAt: createdAt,
            updatedAt: Date(),
            messages: persistedMessages,
            modelRawValue: currentModel.rawValue
        )

        SessionStore.shared.save(session)
    }

    private func generateTitle() -> String {
        if let firstUser = messages.first(where: { $0.role == .user }) {
            let trimmed = firstUser.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let oneLine = trimmed.replacingOccurrences(of: "\n", with: " ")
            if oneLine.count <= 40 {
                return oneLine
            } else {
                return String(oneLine.prefix(40)) + "…"
            }
        }
        return "untitled"
    }
}
