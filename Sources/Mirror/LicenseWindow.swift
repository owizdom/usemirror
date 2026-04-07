import AppKit
import SwiftUI

final class LicenseWindowController {
    static let shared = LicenseWindowController()
    private var window: NSWindow?

    func show() {
        if let win = window, win.isVisible {
            win.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let view = LicenseView(onClose: { [weak self] in
            self?.window?.close()
            self?.window = nil
        })
        let hosting = NSHostingController(rootView: view)

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 460),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.center()
        win.title = "mirror pro"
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

struct LicenseView: View {
    let onClose: () -> Void
    @ObservedObject private var license = LicenseManager.shared
    @State private var key: String = ""
    @State private var isVerifying = false
    @State private var status: String?

    var body: some View {
        VStack(spacing: 22) {
            Image(systemName: license.isPro ? "checkmark.seal.fill" : "sparkles")
                .font(.system(size: 38, weight: .semibold))
                .foregroundStyle(license.isPro ? Color.green : Color.accentColor)
                .padding(.top, 36)

            VStack(spacing: 6) {
                Text(license.isPro ? "you're on mirror pro" : "mirror pro")
                    .font(.system(size: 22, weight: .bold))
                Text(license.isPro
                     ? "voice, unlimited history, smart context — all unlocked."
                     : "voice input, unlimited history, smart context detection.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            if license.isPro {
                Button {
                    license.clearLicense()
                    status = "license removed"
                } label: {
                    Text("remove license")
                        .font(.system(size: 12))
                        .foregroundStyle(.red)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.red.opacity(0.10))
                        )
                }
                .buttonStyle(.plain)
                .padding(.bottom, 28)
            } else {
                proFeatures
                licenseEntry
            }

            Spacer()
        }
        .frame(width: 460, height: 460)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var proFeatures: some View {
        VStack(alignment: .leading, spacing: 8) {
            featureRow("mic", "voice input — talk, mirror types")
            featureRow("clock.arrow.circlepath", "unlimited chat history")
            featureRow("eye.fill", "smart context detection")
            featureRow("display.2", "multi-display capture")
            featureRow("sparkles", "early access to new features")
        }
        .padding(.horizontal, 32)
    }

    private func featureRow(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 12))
                .foregroundStyle(Color.accentColor)
                .frame(width: 16)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(.primary)
            Spacer()
        }
    }

    private var licenseEntry: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                SecureField("paste your license key…", text: $key)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, design: .monospaced))
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(.gray.opacity(0.10))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(.gray.opacity(0.20), lineWidth: 0.5)
                    )

                Button {
                    verify()
                } label: {
                    Text(isVerifying ? "…" : "verify")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(canVerify ? Color.accentColor : Color.gray.opacity(0.3))
                        )
                }
                .buttonStyle(.plain)
                .disabled(!canVerify)
            }

            if let status = status {
                Text(status)
                    .font(.system(size: 11))
                    .foregroundStyle(status.contains("invalid") || status.contains("error") ? .red : .secondary)
            }

            Button {
                license.openPricing()
            } label: {
                HStack(spacing: 5) {
                    Text("buy a license")
                        .font(.system(size: 12, weight: .semibold))
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 9, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.black)
                )
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .padding(.horizontal, 32)
        .padding(.bottom, 24)
    }

    private var canVerify: Bool {
        !key.trimmingCharacters(in: .whitespaces).isEmpty && !isVerifying
    }

    private func verify() {
        isVerifying = true
        status = nil
        license.apply(license: key) { valid in
            isVerifying = false
            if valid {
                status = "valid! pro features unlocked."
                key = ""
            } else {
                status = "license invalid or expired"
            }
        }
    }
}
