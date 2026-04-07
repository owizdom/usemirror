import Foundation
import AppKit

final class LicenseManager: ObservableObject {
    static let shared = LicenseManager()

    @Published private(set) var isPro: Bool = false
    @Published var verificationError: String?

    /// Free-tier limits
    enum FreeLimit {
        static let maxSessions = 5
    }

    /// Verification endpoint on the Mirror backend.
    private static let verifyEndpoint = URL(string: "https://usemirror.vercel.app/api/verify-license")!

    /// Where to send people to buy.
    static let pricingURL = URL(string: "https://usemirror.vercel.app/pricing")!

    private init() {
        // On launch, if a license is stored, optimistically mark Pro and re-verify in the background.
        if let stored = KeychainHelper.getLicenseKey(), !stored.isEmpty {
            isPro = true
            verifyInBackground(license: stored)
        }
    }

    /// Apply a license key entered by the user. Verifies against the backend.
    func apply(license: String, completion: @escaping (Bool) -> Void) {
        let trimmed = license.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion(false)
            return
        }

        verify(license: trimmed) { [weak self] valid in
            DispatchQueue.main.async {
                if valid {
                    KeychainHelper.setLicenseKey(trimmed)
                    self?.isPro = true
                    self?.verificationError = nil
                } else {
                    self?.verificationError = "license invalid or expired"
                }
                completion(valid)
            }
        }
    }

    func clearLicense() {
        KeychainHelper.deleteLicenseKey()
        isPro = false
        verificationError = nil
    }

    private func verifyInBackground(license: String) {
        verify(license: license) { [weak self] valid in
            DispatchQueue.main.async {
                if !valid {
                    // License is no longer valid (e.g. expired). Don't auto-revoke yet to allow offline use,
                    // but flag the error.
                    self?.verificationError = "license could not be verified"
                }
            }
        }
    }

    private func verify(license: String, completion: @escaping (Bool) -> Void) {
        var request = URLRequest(url: Self.verifyEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.timeoutInterval = 10
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["license": license])

        URLSession.shared.dataTask(with: request) { data, response, _ in
            guard let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let valid = json["valid"] as? Bool else {
                completion(false)
                return
            }
            completion(valid)
        }.resume()
    }

    func openPricing() {
        NSWorkspace.shared.open(Self.pricingURL)
    }
}
