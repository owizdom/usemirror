import AppKit
import Foundation

/// Captures the current screen, copies it to the clipboard, and simulates ⌘V into the
/// currently-focused app. Universal "send screen to whatever AI chat is in front of you."
enum SmartPaste {
    static func captureAndPaste() async {
        do {
            let nsImage = try await ScreenCapture.captureCurrentDisplay()

            await MainActor.run {
                let pb = NSPasteboard.general
                pb.clearContents()
                pb.writeObjects([nsImage])
            }

            // Brief delay so the clipboard write settles before the paste fires.
            try await Task.sleep(nanoseconds: 80_000_000) // 80ms

            await MainActor.run {
                sendCmdV()
            }
        } catch {
            await MainActor.run {
                NSSound.beep()
            }
        }
    }

    /// Posts a synthetic ⌘V to the system. Requires Accessibility permission.
    private static func sendCmdV() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let vKeyCode: CGKeyCode = 9 // V

        let down = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true)
        down?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)

        let up = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false)
        up?.flags = .maskCommand
        up?.post(tap: .cghidEventTap)
    }
}
