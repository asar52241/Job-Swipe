import Foundation
import UIKit
import SafariServices

/// OAuth service for HH.ru authentication
final class OAuthService: NSObject, ObservableObject, @unchecked Sendable {
    static let shared = OAuthService()
    
    @Published var isAuthenticated: Bool = false
    @Published var isAuthenticating: Bool = false
    
    private let tokenStorage = TokenStorage.shared
    private var safariViewController: SFSafariViewController?
    
    // MARK: - OAuth Configuration
    private struct OAuthConfig {
        static let clientId = "SHTIR1U2EMF1PV9OF32LUTOTBU5CH3R40QMUDD8D1T0V0OAH75LB5TT9NFGAOUTJ"
        static let clientSecret = "R766T374UR8PIDO516T0ESQ35UBJD3VMMQ9ID8RVFMSCGFBPF00MDCC5S2GG1DEP"
        static let redirectURI = "jobswipe://oauth"
        static let baseURL = "https://hh.ru"
    }
    
    private override init() {
        super.init()
        checkAuthenticationStatus()
    }
    
    // MARK: - Authentication Status
    
    func checkAuthenticationStatus() {
        isAuthenticated = tokenStorage.isAuthenticated()
    }
    
    // MARK: - OAuth Flow
    
    /// Starts the OAuth authorization flow using Safari View Controller
    func startAuthorizationFlow() {
        guard !isAuthenticating else { return }
        
        isAuthenticating = true
        
        let authURL = buildAuthorizationURL()
        
        DispatchQueue.main.async {
            guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                  let rootViewController = windowScene.windows.first?.rootViewController else {
                self.isAuthenticating = false
                print("❌ Could not find root view controller")
                return
            }
            
            let safariVC = SFSafariViewController(url: authURL)
            safariVC.delegate = self
            safariVC.dismissButtonStyle = .cancel
            safariVC.preferredControlTintColor = .systemBlue
            
            self.safariViewController = safariVC
            
            // Present Safari View Controller
            if let presentedVC = rootViewController.presentedViewController {
                presentedVC.present(safariVC, animated: true)
            } else {
                rootViewController.present(safariVC, animated: true)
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
        
        print("✅ Authorization code received: \(String(code.prefix(10)))...")
        
        // Dismiss Safari View Controller
        DispatchQueue.main.async {
            self.safariViewController?.dismiss(animated: true) {
                self.safariViewController = nil
            }
        }
        
        // Exchange code for tokens
        Task {
            await exchangeCodeForTokens(code: code)
        }
    }
    
    /// Manually handle callback for web redirect URLs
    func handleWebCallback(code: String) {
        print("🔗 Handling web callback with code: \(String(code.prefix(10)))...")
        
        DispatchQueue.main.async {
            self.safariViewController?.dismiss(animated: true) {
                self.safariViewController = nil
            }
        }
        
        Task {
            await exchangeCodeForTokens(code: code)
        }
    }
    
    /// Logs out the user and clears stored tokens
    func logout() {
        tokenStorage.clearTokens()
        DispatchQueue.main.async {
            self.isAuthenticated = false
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
            try await refreshTokens(using: tokenInfo.refreshToken)
            
            // Get updated token info
            guard let updatedTokenInfo = tokenStorage.getTokenInfo() else {
                throw OAuthError.tokenRefreshFailed
            }
            return updatedTokenInfo.accessToken
        }
        
        return tokenInfo.accessToken
    }
    
    // MARK: - Private Methods
    
    private func buildAuthorizationURL() -> URL {
        var components = URLComponents(string: "\(OAuthConfig.baseURL)/oauth/authorize")!
        components.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: OAuthConfig.clientId),
            URLQueryItem(name: "redirect_uri", value: OAuthConfig.redirectURI)
        ]
        return components.url!
    }
    
    private func exchangeCodeForTokens(code: String) async {
        do {
            let tokenResponse = try await performTokenRequest(
                grantType: "authorization_code",
                parameters: [
                    "code": code,
                    "redirect_uri": OAuthConfig.redirectURI
                ]
            )
            
            // Store tokens securely
            tokenStorage.storeTokens(
                accessToken: tokenResponse.accessToken,
                refreshToken: tokenResponse.refreshToken,
                expiresIn: TimeInterval(tokenResponse.expiresIn)
            )
            
            DispatchQueue.main.async {
                self.isAuthenticated = true
                self.isAuthenticating = false
            }
            
            print("✅ OAuth tokens obtained and stored successfully")
            
        } catch {
            print("❌ Failed to exchange code for tokens: \(error)")
            handleAuthenticationFailure()
        }
    }
    
    private func handleAuthenticationFailure() {
        DispatchQueue.main.async {
            self.isAuthenticating = false
            self.safariViewController?.dismiss(animated: true) {
                self.safariViewController = nil
            }
        }
    }
    
    private func refreshTokens(using refreshToken: String) async throws {
        let tokenResponse = try await performTokenRequest(
            grantType: "refresh_token",
            parameters: [
                "refresh_token": refreshToken
            ]
        )
        
        // Update stored access token
        tokenStorage.updateAccessToken(
            tokenResponse.accessToken,
            expiresIn: TimeInterval(tokenResponse.expiresIn)
        )
        
        print("✅ Access token refreshed successfully")
    }
    
    private func performTokenRequest(grantType: String, parameters: [String: String]) async throws -> TokenResponse {
        let url = URL(string: "\(OAuthConfig.baseURL)/oauth/token")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        
        // Build request body
        var bodyParameters = parameters
        bodyParameters["grant_type"] = grantType
        bodyParameters["client_id"] = OAuthConfig.clientId
        bodyParameters["client_secret"] = OAuthConfig.clientSecret
        
        let bodyString = bodyParameters
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? $0.value)" }
            .joined(separator: "&")
        
        request.httpBody = bodyString.data(using: .utf8)
        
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
}

// MARK: - Safari View Controller Delegate

extension OAuthService: SFSafariViewControllerDelegate {
    func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
        // User cancelled the OAuth flow
        handleAuthenticationFailure()
    }
}

// MARK: - Response Models

private struct TokenResponse: Codable {
    let accessToken: String
    let tokenType: String
    let expiresIn: Int
    let refreshToken: String
    
    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case tokenType = "token_type"
        case expiresIn = "expires_in"
        case refreshToken = "refresh_token"
    }
}

private struct TokenErrorResponse: Codable {
    let error: String
    let errorDescription: String?
    
    enum CodingKeys: String, CodingKey {
        case error
        case errorDescription = "error_description"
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
        }
    }
} 