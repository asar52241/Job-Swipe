import Foundation
import Security

/// Secure token storage using iOS Keychain
final class TokenStorage {
    static let shared = TokenStorage()
    
    private init() {}
    
    // MARK: - Keychain Keys
    private enum KeychainKey {
        static let accessToken = "superjob_access_token"
        static let refreshToken = "superjob_refresh_token"
        static let tokenExpiration = "superjob_token_expiration"
    }
    
    // MARK: - Token Model
    struct TokenInfo {
        let accessToken: String
        let refreshToken: String
        let expirationDate: Date
        
        var isExpired: Bool {
            return Date() >= expirationDate
        }
        
        var isExpiringSoon: Bool {
            // Consider token expiring soon if less than 5 minutes remaining
            return Date().addingTimeInterval(300) >= expirationDate
        }
    }
    
    // MARK: - Public Methods
    
    /// Stores OAuth tokens securely in Keychain
    func storeTokens(accessToken: String, refreshToken: String, expiresIn: TimeInterval) {
        let expirationDate = Date().addingTimeInterval(expiresIn)
        
        // Store access token
        store(value: accessToken, for: KeychainKey.accessToken)
        
        // Store refresh token
        store(value: refreshToken, for: KeychainKey.refreshToken)
        
        // Store expiration date as timestamp
        let timestamp = String(expirationDate.timeIntervalSince1970)
        store(value: timestamp, for: KeychainKey.tokenExpiration)
    }
    
    /// Retrieves stored token information
    func getTokenInfo() -> TokenInfo? {
        guard let accessToken = retrieve(key: KeychainKey.accessToken),
              let refreshToken = retrieve(key: KeychainKey.refreshToken),
              let expirationString = retrieve(key: KeychainKey.tokenExpiration),
              let expirationTimestamp = Double(expirationString) else {
            return nil
        }
        
        let expirationDate = Date(timeIntervalSince1970: expirationTimestamp)
        return TokenInfo(
            accessToken: accessToken,
            refreshToken: refreshToken,
            expirationDate: expirationDate
        )
    }
    
    /// Updates access token after refresh
    func updateAccessToken(_ newAccessToken: String, expiresIn: TimeInterval) {
        let expirationDate = Date().addingTimeInterval(expiresIn)
        
        store(value: newAccessToken, for: KeychainKey.accessToken)
        
        let timestamp = String(expirationDate.timeIntervalSince1970)
        store(value: timestamp, for: KeychainKey.tokenExpiration)
    }
    
    /// Clears all stored tokens (logout)
    func clearTokens() {
        delete(key: KeychainKey.accessToken)
        delete(key: KeychainKey.refreshToken)
        delete(key: KeychainKey.tokenExpiration)
    }
    
    /// Checks if user is currently authenticated
    func isAuthenticated() -> Bool {
        return getTokenInfo() != nil
    }
    
    // MARK: - Private Keychain Methods
    
    private func store(value: String, for key: String) {
        guard let data = value.data(using: .utf8) else { return }
        
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: Bundle.main.bundleIdentifier ?? "JobSwipe",
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        
        // Delete existing item first
        SecItemDelete(query as CFDictionary)
        
        // Add new item
        let status = SecItemAdd(query as CFDictionary, nil)
        
        if status != errSecSuccess {
            print("⚠️ Failed to store \(key) in Keychain. Status: \(status)")
        }
    }
    
    private func retrieve(key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: Bundle.main.bundleIdentifier ?? "JobSwipe",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        
        guard status == errSecSuccess,
              let data = result as? Data,
              let string = String(data: data, encoding: .utf8) else {
            return nil
        }
        
        return string
    }
    
    private func delete(key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: Bundle.main.bundleIdentifier ?? "JobSwipe"
        ]
        
        SecItemDelete(query as CFDictionary)
    }
}
