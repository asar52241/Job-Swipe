import Foundation

enum SuperJobConfig {
    static let clientId = "4206"
    static let apiBaseURL = "https://api.superjob.ru"
    static let authBaseURL = "https://www.superjob.ru"
    static let redirectURI = "jobswipe://oauth"
    static let redirectScheme = "jobswipe"
    static let defaultTownId = "4"

    static var secretKey: String? {
        if let value = Bundle.main.object(forInfoDictionaryKey: "SUPERJOB_SECRET_KEY") as? String,
           isUsableSecret(value) {
            return value
        }

        let environmentValue = ProcessInfo.processInfo.environment["SUPERJOB_SECRET_KEY"]
        if let environmentValue, isUsableSecret(environmentValue) {
            return environmentValue
        }

        return nil
    }

    private static func isUsableSecret(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && !trimmed.contains("$(")
    }
}
