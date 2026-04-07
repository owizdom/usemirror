import Foundation
import AppKit

enum AnthropicError: Error, LocalizedError {
    case noAPIKey
    case invalidResponse
    case apiError(Int, String)
    case decodingError(String)

    var errorDescription: String? {
        switch self {
        case .noAPIKey: return "no api key configured"
        case .invalidResponse: return "invalid response from anthropic"
        case .apiError(let code, let body): return "anthropic error \(code): \(body)"
        case .decodingError(let msg): return "decoding error: \(msg)"
        }
    }
}

struct AnthropicClient {
    let apiKey: String
    let model: AnthropicModel

    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!

    /// Streams a message to Anthropic. Calls onText for each text delta on the main queue.
    /// Calls onComplete when finished (success or error).
    func streamMessage(
        userText: String,
        userImageBase64: String?,
        history: [ChatMessage],
        onText: @escaping (String) -> Void,
        onComplete: @escaping (Result<Void, Error>) -> Void
    ) {
        Task.detached {
            do {
                try await self.streamInternal(
                    userText: userText,
                    userImageBase64: userImageBase64,
                    history: history,
                    onText: onText
                )
                DispatchQueue.main.async {
                    onComplete(.success(()))
                }
            } catch {
                DispatchQueue.main.async {
                    onComplete(.failure(error))
                }
            }
        }
    }

    private func streamInternal(
        userText: String,
        userImageBase64: String?,
        history: [ChatMessage],
        onText: @escaping (String) -> Void
    ) async throws {
        var messages: [[String: Any]] = []

        // Convert prior history into Anthropic message format
        for msg in history where !msg.text.isEmpty || msg.image != nil {
            var content: [[String: Any]] = []
            if msg.role == .user, let img = msg.image,
               let base64 = ScreenCapture.encodeAsBase64PNG(img) {
                content.append([
                    "type": "image",
                    "source": [
                        "type": "base64",
                        "media_type": "image/png",
                        "data": base64
                    ]
                ])
            }
            if !msg.text.isEmpty {
                content.append(["type": "text", "text": msg.text])
            }
            if !content.isEmpty {
                messages.append([
                    "role": msg.role == .user ? "user" : "assistant",
                    "content": content
                ])
            }
        }

        // Add the new user message
        var newContent: [[String: Any]] = []
        if let imageBase64 = userImageBase64 {
            newContent.append([
                "type": "image",
                "source": [
                    "type": "base64",
                    "media_type": "image/png",
                    "data": imageBase64
                ]
            ])
        }
        newContent.append(["type": "text", "text": userText])
        messages.append(["role": "user", "content": newContent])

        let body: [String: Any] = [
            "model": model.rawValue,
            "max_tokens": 4096,
            "stream": true,
            "system": "You are Mirror, a helpful AI assistant that always sees the user's screen via attached images. You help with coding, debugging, design, learning, and any visual context the user shares. Be concise and direct. Use markdown including code blocks with language tags.",
            "messages": messages
        ]

        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.timeoutInterval = 120

        let (bytes, response) = try await URLSession.shared.bytes(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw AnthropicError.invalidResponse
        }

        if httpResponse.statusCode != 200 {
            var errorText = ""
            for try await line in bytes.lines {
                errorText += line + "\n"
                if errorText.count > 2000 { break }
            }
            throw AnthropicError.apiError(httpResponse.statusCode, errorText)
        }

        // Parse SSE events
        for try await line in bytes.lines {
            guard line.hasPrefix("data: ") else { continue }
            let jsonString = String(line.dropFirst(6))
            guard let data = jsonString.data(using: .utf8) else { continue }
            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }

            if let type = json["type"] as? String, type == "content_block_delta" {
                if let delta = json["delta"] as? [String: Any],
                   let textDelta = delta["text"] as? String {
                    DispatchQueue.main.async {
                        onText(textDelta)
                    }
                }
            }
        }
    }
}
