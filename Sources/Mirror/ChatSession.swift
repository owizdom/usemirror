import Foundation
import AppKit

/// Codable persistence representation of a chat message.
struct PersistedMessage: Codable {
    let id: UUID
    let role: String   // "user" or "assistant"
    let text: String
    let imageData: Data?
    let timestamp: Date
}

/// A saved chat conversation.
struct ChatSession: Identifiable, Codable {
    let id: UUID
    var title: String
    var createdAt: Date
    var updatedAt: Date
    var messages: [PersistedMessage]
    var modelRawValue: String

    /// Convert PersistedMessages back into runtime ChatMessages (with NSImage).
    func toRuntimeMessages() -> [ChatMessage] {
        messages.map { p in
            var msg = ChatMessage(role: p.role == "user" ? .user : .assistant, text: p.text)
            if let data = p.imageData {
                msg.image = NSImage(data: data)
            }
            return msg
        }
    }
}
