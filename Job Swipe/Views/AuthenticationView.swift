import SwiftUI

/// Authentication view for HH.ru OAuth login
struct AuthenticationView: View {
    @EnvironmentObject private var oauthService: OAuthService
    @State private var showingError = false
    
    var body: some View {
        VStack(spacing: 30) {
            Spacer()
            
            // App Logo/Icon
            VStack(spacing: 16) {
                Image(systemName: "briefcase.circle.fill")
                    .font(.system(size: 80))
                    .foregroundStyle(.blue.gradient)
                
                Text("JobSwipe")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
                
                Text("Свайпайте вакансии из HeadHunter")
                    .font(.headline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            Spacer()
            
            // Authentication Content
            VStack(spacing: 20) {
                Text("Войдите, чтобы получить доступ к актуальным вакансиям")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                // Login Button
                Button(action: {
                    oauthService.startAuthorizationFlow()
                }) {
                    HStack {
                        if oauthService.isAuthenticating {
                            ProgressView()
                                .scaleEffect(0.8)
                                .tint(.white)
                        } else {
                            Image(systemName: "person.circle.fill")
                                .font(.title2)
                        }
                        
                        Text(oauthService.isAuthenticating ? "Авторизация..." : "Войти через HeadHunter")
                            .font(.headline)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(
                        LinearGradient(
                            colors: [Color.blue, Color.blue.opacity(0.8)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(12)
                    .shadow(color: .blue.opacity(0.3), radius: 8, x: 0, y: 4)
                }
                .disabled(oauthService.isAuthenticating)
                .padding(.horizontal)
                
                // Privacy Note
                VStack(spacing: 8) {
                    Text("Безопасная авторизация")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.green)
                    
                    Text("Мы не храним ваш пароль. Авторизация происходит через официальный сайт HeadHunter.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal)
            }
            
            Spacer()
        }
        .padding()
        .background(
            LinearGradient(
                colors: [
                    Color(.systemBackground),
                    Color(.systemBackground).opacity(0.8)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }
}

// MARK: - Preview

struct AuthenticationView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            AuthenticationView()
                .environmentObject(OAuthService.shared)
                .preferredColorScheme(.light)
                .previewDisplayName("Light Mode")
            
            AuthenticationView()
                .environmentObject(OAuthService.shared)
                .preferredColorScheme(.dark)
                .previewDisplayName("Dark Mode")
        }
    }
} 