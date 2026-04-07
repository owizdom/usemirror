import Foundation
import AppKit

final class SessionStore: ObservableObject {
    static let shared = SessionStore()

    @Published var sessions: [ChatSession] = []

    private let storageDir: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    private init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        storageDir = appSupport.appendingPathComponent("Mirror/sessions", isDirectory: true)
        try? FileManager.default.createDirectory(at: storageDir, withIntermediateDirectories: true)

        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        encoder = e

        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        decoder = d

        loadAll()
    }

    func loadAll() {
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: storageDir,
            includingPropertiesForKeys: nil
        ) else {
            sessions = []
            return
        }

        var loaded: [ChatSession] = []
        for file in files where file.pathExtension == "json" {
            if let data = try? Data(contentsOf: file),
               let session = try? decoder.decode(ChatSession.self, from: data) {
                loaded.append(session)
            }
        }
        sessions = loaded.sorted { $0.updatedAt > $1.updatedAt }
    }

    func save(_ session: ChatSession) {
        let url = storageDir.appendingPathComponent("\(session.id.uuidString).json")
        if let data = try? encoder.encode(session) {
            try? data.write(to: url)
        }

        if let idx = sessions.firstIndex(where: { $0.id == session.id }) {
            sessions[idx] = session
        } else {
            sessions.insert(session, at: 0)
        }
        sessions.sort { $0.updatedAt > $1.updatedAt }
    }

    func delete(_ session: ChatSession) {
        let url = storageDir.appendingPathComponent("\(session.id.uuidString).json")
        try? FileManager.default.removeItem(at: url)
        sessions.removeAll { $0.id == session.id }
    }

    func clearAll() {
        for session in sessions {
            let url = storageDir.appendingPathComponent("\(session.id.uuidString).json")
            try? FileManager.default.removeItem(at: url)
        }
        sessions.removeAll()
    }

    func session(withId id: UUID) -> ChatSession? {
        sessions.first { $0.id == id }
    }
}
