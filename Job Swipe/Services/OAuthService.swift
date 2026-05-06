import Foundation
import UIKit

/// OAuth service for SuperJob authentication
final class OAuthService: ObservableObject, @unchecked Sendable {
    static let shared = OAuthService()

    @Published var isAuthenticated: Bool = false
    @Published var isAuthenticating: Bool = false
    @Published var authenticationError: String?

    private let tokenStorage = TokenStorage.shared

    private let stateLock = NSLock()
    private var authorizationCodeInFlight: String?
    private var refreshTask: Task<Void, Error>?

    /// Atomically claims a callback code. Returns `true` if this is the first
    /// time we see this code (caller should proceed); `false` if it is a duplicate.
    private func claimAuthorizationCode(_ code: String) -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        if authorizationCodeInFlight == code {
            return false
        }
        authorizationCodeInFlight = code
        return true
    }

    private func clearAuthorizationCode() {
        stateLock.lock()
        authorizationCodeInFlight = nil
        stateLock.unlock()
    }

    // MARK: - OAuth Configuration
    private struct OAuthConfig {
        static let clientId = SuperJobConfig.clientId
        static let redirectURI = SuperJobConfig.redirectURI
        static let authBaseURL = SuperJobConfig.authBaseURL
        static let apiBaseURL = SuperJobConfig.apiBaseURL
    }

    private init() {
        checkAuthenticationStatus()
    }
    
    // MARK: - Authentication Status
    
    func checkAuthenticationStatus() {
        isAuthenticated = tokenStorage.isAuthenticated()
    }
    
    // MARK: - OAuth Flow
    
    /// Starts the OAuth authorization flow by opening Safari.
    /// Safari is used instead of ASWebAuthenticationSession so that social logins
    /// (e.g. Yandex) can use their own app-to-app redirects without being blocked.
    func startAuthorizationFlow(prefersEphemeralSession: Bool = false) {
        guard !isAuthenticating else { return }

        isAuthenticating = true
        authenticationError = nil
        clearAuthorizationCode()

        guard let authURL = buildAuthorizationURL() else {
            handleAuthenticationFailure()
            return
        }

        DispatchQueue.main.async {
            UIApplication.shared.open(authURL) { [weak self] success in
                if !success {
                    self?.handleAuthenticationFailure()
                }
            }
        }
    }
    
    /// Handles the OAuth callback URL from the redirect
    func handleCallback(url: URL) {
        print("🔗 Handling callback URL: \(url.absoluteString)")
        
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let queryItems = components.queryItems else {
            print("❌ Failed to parse callback URL components")
            handleAuthenticationFailure()
            return
        }
        
        // Check for error parameter
        if let error = queryItems.first(where: { $0.name == "error" })?.value {
            print("❌ OAuth error: \(error)")
            handleAuthenticationFailure()
            return
        }
        
        // Extract authorization code
        guard let code = queryItems.first(where: { $0.name == "code" })?.value else {
            print("❌ No authorization code found in callback")
            handleAuthenticationFailure()
            return
        }

        guard claimAuthorizationCode(code) else {
            print("ℹ️ Ignoring duplicate OAuth callback")
            return
        }

        print("✅ Authorization code received: \(String(code.prefix(10)))...")

        // Exchange code for tokens
        Task {
            await exchangeCodeForTokens(code: code)
        }
    }

    /// Manually handle callback for web redirect URLs
    func handleWebCallback(code: String) {
        guard claimAuthorizationCode(code) else {
            print("ℹ️ Ignoring duplicate OAuth callback")
            return
        }

        print("🔗 Handling web callback with code: \(String(code.prefix(10)))...")

        Task {
            await exchangeCodeForTokens(code: code)
        }
    }
    
    /// Logs out the user and clears stored tokens
    func logout() {
        tokenStorage.clearTokens()
        DispatchQueue.main.async {
            self.isAuthenticated = false
            self.authenticationError = nil
        }
    }
    
    // MARK: - Token Management
    
    /// Ensures we have a valid access token, refreshing if necessary
    func ensureValidToken() async throws -> String {
        guard let tokenInfo = tokenStorage.getTokenInfo() else {
            throw OAuthError.notAuthenticated
        }

        // If token is expired or expiring soon, refresh it
        if tokenInfo.isExpired || tokenInfo.isExpiringSoon {
            try await performSerializedRefresh(using: tokenInfo.refreshToken)

            // Get updated token info
            guard let updatedTokenInfo = tokenStorage.getTokenInfo() else {
                throw OAuthError.tokenRefreshFailed
            }
            return updatedTokenInfo.accessToken
        }

        return tokenInfo.accessToken
    }

    func refreshStoredToken() async throws {
        guard let tokenInfo = tokenStorage.getTokenInfo() else {
            throw OAuthError.notAuthenticated
        }

        try await performSerializedRefresh(using: tokenInfo.refreshToken)
    }

    /// Coalesces concurrent refresh attempts onto a single in-flight Task.
    /// Subsequent callers await the existing refresh and then re-read the keychain
    /// instead of consuming the refresh token a second time.
    private func performSerializedRefresh(using refreshToken: String) async throws {
        stateLock.lock()
        if let existing = refreshTask {
            stateLock.unlock()
            try await existing.value
            return
        }

        let task = Task { [weak self] in
            defer {
                self?.stateLock.lock()
                self?.refreshTask = nil
                self?.stateLock.unlock()
            }
            try await self?.refreshTokens(using: refreshToken)
        }
        refreshTask = task
        stateLock.unlock()

        try await task.value
    }
    
    // MARK: - Private Methods
    
    private func buildAuthorizationURL() -> URL? {
        guard var components = URLComponents(string: "\(OAuthConfig.authBaseURL)/authorize/") else {
            return nil
        }
        components.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: OAuthConfig.clientId),
            URLQueryItem(name: "redirect_uri", value: OAuthConfig.redirectURI)
        ]
        return components.url
    }
    
    private func exchangeCodeForTokens(code: String) async {
        do {
            let tokenResponse = try await performTokenRequest(
                parameters: [
                    "grant_type": "authorization_code",
                    "code": code,
                    "redirect_uri": OAuthConfig.redirectURI
                ]
            )
            
            guard let refreshToken = tokenResponse.refreshToken else {
                throw OAuthError.invalidResponse
            }

            // Store tokens securely
            tokenStorage.storeTokens(
                accessToken: tokenResponse.accessToken,
                refreshToken: refreshToken,
                expiresIn: TimeInterval(tokenResponse.expiresIn)
            )
            
            clearAuthorizationCode()
            DispatchQueue.main.async {
                self.isAuthenticated = true
                self.isAuthenticating = false
                self.authenticationError = nil
            }
            
            print("✅ OAuth tokens obtained and stored successfully")
            
        } catch {
            print("❌ Failed to exchange code for tokens: \(error)")
            handleAuthenticationFailure()
        }
    }
    
    private func handleAuthenticationFailure() {
        clearAuthorizationCode()
        DispatchQueue.main.async {
            self.isAuthenticating = false
            self.authenticationError = "Не удалось войти через SuperJob. Попробуйте обычный вход или чистую сессию."
        }
    }

    private func cancelAuthentication() {
        clearAuthorizationCode()
        DispatchQueue.main.async {
            self.isAuthenticating = false
        }
    }
    
    private func refreshTokens(using refreshToken: String) async throws {
        let tokenResponse = try await performRefreshTokenRequest(refreshToken: refreshToken)
        
        tokenStorage.storeTokens(
            accessToken: tokenResponse.accessToken,
            refreshToken: tokenResponse.refreshToken ?? refreshToken,
            expiresIn: TimeInterval(tokenResponse.expiresIn)
        )
        
        print("✅ Access token refreshed successfully")
    }
    
    private func performTokenRequest(parameters: [String: String]) async throws -> TokenResponse {
        guard let clientSecret = SuperJobConfig.secretKey else {
            throw OAuthError.configurationMissing("SUPERJOB_SECRET_KEY")
        }

        guard let url = URL(string: "\(OAuthConfig.apiBaseURL)/2.0/oauth2/access_token/") else {
            throw OAuthError.invalidResponse
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(clientSecret, forHTTPHeaderField: "X-Api-App-Id")
        
        // Build request body
        var bodyParameters = parameters
        bodyParameters["client_id"] = OAuthConfig.clientId
        bodyParameters["client_secret"] = clientSecret
        
        request.httpBody = formURLEncodedData(bodyParameters)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw OAuthError.invalidResponse
        }
        
        guard httpResponse.statusCode == 200 else {
            if let errorData = try? JSONDecoder().decode(TokenErrorResponse.self, from: data) {
                throw OAuthError.serverError(errorData.error, errorData.errorDescription)
            }
            throw OAuthError.httpError(httpResponse.statusCode)
        }
        
        do {
            return try JSONDecoder().decode(TokenResponse.self, from: data)
        } catch {
            throw OAuthError.decodingError(error)
        }
    }

    private func performRefreshTokenRequest(refreshToken: String) async throws -> TokenResponse {
        guard let clientSecret = SuperJobConfig.secretKey else {
            throw OAuthError.configurationMissing("SUPERJOB_SECRET_KEY")
        }

        guard let url = URL(string: "\(OAuthConfig.apiBaseURL)/2.0/oauth2/refresh_token/") else {
            throw OAuthError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(clientSecret, forHTTPHeaderField: "X-Api-App-Id")
        request.httpBody = formURLEncodedData([
            "refresh_token": refreshToken,
            "client_id": OAuthConfig.clientId,
            "client_secret": clientSecret
        ])

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw OAuthError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            if let errorData = try? JSONDecoder().decode(TokenErrorResponse.self, from: data) {
                throw OAuthError.serverError(errorData.error, errorData.errorDescription)
            }
            throw OAuthError.httpError(httpResponse.statusCode)
        }

        do {
            return try JSONDecoder().decode(TokenResponse.self, from: data)
        } catch {
            throw OAuthError.decodingError(error)
        }
    }

    private func formURLEncodedData(_ parameters: [String: String]) -> Data? {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        let body = parameters
            .sorted { $0.key < $1.key }
            .map { key, value in
                let encodedKey = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
                let encodedValue = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
                return "\(encodedKey)=\(encodedValue)"
            }
            .joined(separator: "&")
        return body.data(using: .utf8)
    }
}

// MARK: - Response Models

private struct TokenResponse: Codable {
    let accessToken: String
    let tokenType: String
    let expiresIn: Int
    let refreshToken: String?
    
    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case tokenType = "token_type"
        case expiresIn = "expires_in"
        case refreshToken = "refresh_token"
    }
}

private struct TokenErrorResponse: Decodable {
    let error: String
    let errorDescription: String?

    enum CodingKeys: String, CodingKey {
        case error
        case errorDescription = "error_description"
    }

    enum NestedErrorKeys: String, CodingKey {
        case code
        case message
        case error
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        if let error = try? container.decode(String.self, forKey: .error) {
            self.error = error
            self.errorDescription = try? container.decodeIfPresent(String.self, forKey: .errorDescription)
            return
        }

        let nested = try container.nestedContainer(keyedBy: NestedErrorKeys.self, forKey: .error)
        let code = try? nested.decodeIfPresent(Int.self, forKey: .code)
        self.error = (try? nested.decodeIfPresent(String.self, forKey: .error)) ??
            code.map(String.init) ??
            "unknown_error"
        self.errorDescription = (try? nested.decodeIfPresent(String.self, forKey: .message)) ??
            (try? container.decodeIfPresent(String.self, forKey: .errorDescription))
    }
}

// MARK: - OAuth Errors

enum OAuthError: LocalizedError {
    case notAuthenticated
    case invalidResponse
    case httpError(Int)
    case serverError(String, String?)
    case decodingError(Error)
    case tokenRefreshFailed
    case configurationMissing(String)
    
    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "User is not authenticated"
        case .invalidResponse:
            return "Invalid response from server"
        case .httpError(let code):
            return "HTTP error: \(code)"
        case .serverError(let error, let description):
            return "Server error: \(error). \(description ?? "")"
        case .decodingError(let error):
            return "Failed to decode response: \(error.localizedDescription)"
        case .tokenRefreshFailed:
            return "Failed to refresh access token"
        case .configurationMissing(let key):
            return "Missing \(key). Add it to the app configuration before using SuperJob."
        }
    }
}
