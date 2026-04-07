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
                // Snapshot history BEFORE adding new messages
                let history = self.messages

                // Add user message
                let userMessage = ChatMessage(role: .user, text: trimmed, image: capturedImage)
                self.messages.append(userMessage)

                // Add streaming assistant placeholder
                let assistantMessage = ChatMessage(role: .assistant, text: "", isStreaming: true)
                self.messages.append(assistantMessage)
                let assistantId = assistantMessage.id

                // Stream
                let client = AnthropicClient(apiKey: apiKey, model: self.currentModel)
                client.streamMessage(
                    userText: trimmed,
                    userImageBase64: imageBase64,
                    history: history,
                    onText: { [weak self] textDelta in
                        guard let self = self else { return }
                        if let idx = self.messages.firstIndex(where: { $0.id == assistantId }) {
                            self.messages[idx].text += textDelta
                            // Force publish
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
}
