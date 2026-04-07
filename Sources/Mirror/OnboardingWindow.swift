import AppKit
import SwiftUI

final class OnboardingWindowController {
    static let shared = OnboardingWindowController()
    private var window: NSWindow?

    func show(onComplete: @escaping () -> Void) {
        if let win = window, win.isVisible {
            win.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let view = OnboardingView(onComplete: { [weak self] in
            self?.window?.close()
            self?.window = nil
            onComplete()
        })
        let hosting = NSHostingController(rootView: view)

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 480),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.center()
        win.title = "welcome to mirror"
        win.titleVisibility = .hidden
        win.titlebarAppearsTransparent = true
        win.isReleasedWhenClosed = false
        win.contentViewController = hosting
        win.isMovableByWindowBackground = true

        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        window = win
    }
}

struct OnboardingView: View {
    let onComplete: () -> Void
    @State private var apiKey: String = ""
    @State private var error: String?
    @State private var isWorking = false

    var body: some View {
        VStack(spacing: 22) {
            Image(systemName: "eye.fill")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(.primary)
                .padding(.top, 36)

            VStack(spacing: 6) {
                Text("welcome to mirror")
                    .font(.system(size: 22, weight: .bold))
                Text("your ai already sees what you see.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("paste your anthropic api key")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)

                SecureField("sk-ant-...", text: $apiKey)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, design: .monospaced))
                    .padding(11)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(.gray.opacity(0.10))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(.gray.opacity(0.22), lineWidth: 0.5)
                    )

                if let err = error {
                    Text(err)
                        .font(.system(size: 11))
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Link(destination: URL(string: "https://console.anthropic.com/settings/keys")!) {
                    HStack(spacing: 4) {
                        Text("get a free anthropic api key")
                            .font(.system(size: 11))
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9))
                    }
                    .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 32)

            Button {
                saveAndContinue()
            } label: {
                Text(isWorking ? "checking…" : "continue")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(canContinue ? Color.accentColor : Color.gray.opacity(0.3))
                    )
            }
            .buttonStyle(.plain)
            .disabled(!canContinue)
            .padding(.horizontal, 32)

            VStack(spacing: 4) {
                Text("your key stays in your mac keychain.")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                Text("mirror has no backend, no telemetry.")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
            .padding(.bottom, 28)
        }
        .frame(width: 480, height: 480)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var canContinue: Bool {
        let trimmed = apiKey.trimmingCharacters(in: .whitespaces)
        return !trimmed.isEmpty && trimmed.hasPrefix("sk-") && !isWorking
    }

    private func saveAndContinue() {
        let trimmed = apiKey.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        isWorking = true
        error = nil

        // Save key
        KeychainHelper.setAPIKey(trimmed)
        UserDefaults.standard.set(true, forKey: "mirror.didOnboard")

        // Trigger screen recording permission via a capture attempt.
        Task {
            do {
                _ = try await ScreenCapture.captureCurrentDisplay()
                await MainActor.run {
                    isWorking = false
                    onComplete()
                }
            } catch {
                await MainActor.run {
                    isWorking = false
                    self.error = "screen recording permission needed. open system settings → privacy & security → screen recording, enable mirror, then click continue again."
                }
            }
        }
    }
}
