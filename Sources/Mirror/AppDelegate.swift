import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        setupStatusItem()
        setupHotKeys()

        let didOnboard = UserDefaults.standard.bool(forKey: "mirror.didOnboard")
        let hasKey = KeychainHelper.getAPIKey() != nil

        if !didOnboard || !hasKey {
            // Slight delay so the menubar is alive before the window pops
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                OnboardingWindowController.shared.show {
                    // After onboarding, show the chat window once so the user knows where it lives.
                    ChatWindowController.shared.show()
                }
            }
        }
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "eye.fill", accessibilityDescription: "Mirror")
            image?.isTemplate = true
            button.image = image
            button.action = #selector(statusItemClicked)
            button.target = self
        }
    }

    private func setupHotKeys() {
        HotKeyManager.shared.register(
            onSummon: {
                ChatWindowController.shared.toggle()
            },
            onSmartPaste: {
                Task {
                    await SmartPaste.captureAndPaste()
                }
            }
        )
    }

    @objc private func statusItemClicked() {
        ChatWindowController.shared.toggle()
    }
}
