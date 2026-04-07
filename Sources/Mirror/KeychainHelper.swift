import Foundation
import Security

enum KeychainHelper {
    private static let service = "com.mirror.app"
    private static let apiKeyAccount = "anthropic-api-key"
    private static let licenseAccount = "mirror-license-key"

    static func setAPIKey(_ key: String) {
        save(account: apiKeyAccount, value: key)
    }

    static func getAPIKey() -> String? {
        load(account: apiKeyAccount)
    }

    static func deleteAPIKey() {
        delete(account: apiKeyAccount)
    }

    static func setLicenseKey(_ key: String) {
        save(account: licenseAccount, value: key)
    }

    static func getLicenseKey() -> String? {
        load(account: licenseAccount)
    }

    static func deleteLicenseKey() {
        delete(account: licenseAccount)
    }

    private static func save(account: String, value: String) {
        guard let data = value.data(using: .utf8) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        var newItem = query
        newItem[kSecValueData as String] = data
        SecItemAdd(newItem as CFDictionary, nil)
    }

    private static func load(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
