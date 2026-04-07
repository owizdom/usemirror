import AppKit
import Foundation

/// Detects which app is currently focused and infers whether it's a known
/// AI coding context (Cursor, Claude, ChatGPT, terminal, etc.).
final class ContextDetector: ObservableObject {
    static let shared = ContextDetector()

    enum AIContext: String {
        case cursor = "cursor"
        case claude = "claude"
        case chatgpt = "chatgpt"
        case codex = "codex"
        case terminal = "terminal"
        case browser = "browser"
        case other = "other"

        var symbolName: String {
            switch self {
            case .cursor, .claude, .chatgpt, .codex, .terminal: return "eye.fill"
            case .browser: return "eye"
            case .other: return "eye"
            }
        }

        var isAIReady: Bool {
            switch self {
            case .cursor, .claude, .chatgpt, .codex, .terminal: return true
            case .browser, .other: return false
            }
        }
    }

    @Published private(set) var current: AIContext = .other
    @Published private(set) var frontAppName: String = ""

    private var observer: NSObjectProtocol?

    private init() {
        startWatching()
        checkCurrentApp()
    }

    deinit {
        if let observer = observer {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }

    private func startWatching() {
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.checkCurrentApp()
        }
    }

    private func checkCurrentApp() {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            current = .other
            frontAppName = ""
            return
        }

        let bundleId = app.bundleIdentifier ?? ""
        let name = app.localizedName ?? ""
        frontAppName = name

        // Bundle ID matching first (precise)
        switch bundleId {
        case "com.todesktop.230313mzl4w4u92":
            current = .cursor
            return
        case "com.openai.chat":
            current = .chatgpt
            return
        case "com.anthropic.claudefordesktop", "ai.anthropic.claude":
            current = .claude
            return
        case "com.apple.Terminal", "com.googlecode.iterm2",
             "dev.warp.Warp-Stable", "com.github.wez.wezterm",
             "io.alacritty", "co.zeit.hyper":
            current = .terminal
            return
        case "com.apple.Safari", "com.google.Chrome", "company.thebrowser.Browser",
             "com.brave.Browser", "org.mozilla.firefox", "com.microsoft.edgemac":
            current = .browser
            return
        default:
            break
        }

        // Name fallback
        let lower = name.lowercased()
        if lower.contains("cursor") {
            current = .cursor
        } else if lower.contains("claude") {
            current = .claude
        } else if lower.contains("chatgpt") {
            current = .chatgpt
        } else if lower.contains("terminal") || lower.contains("iterm") || lower.contains("warp") {
            current = .terminal
        } else {
            current = .other
        }
    }
}
