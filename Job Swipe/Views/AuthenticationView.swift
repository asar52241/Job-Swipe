import SwiftUI

/// Authentication view for SuperJob OAuth login.
struct AuthenticationView: View {
    @EnvironmentObject private var oauthService: OAuthService

    var body: some View {
        VStack(spacing: 28) {
            Spacer()

            VStack(spacing: 12) {
                Text("Вход и регистрация")
                    .font(.system(size: 29, weight: .bold))
                    .fontWeight(.bold)
                    .foregroundColor(.primary)

                Text("SuperJob откроется в системном окне iOS. На следующем экране можно выбрать телефон, email или соцсети, если они доступны в SuperJob.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.horizontal)
            }

            Spacer()

            VStack(spacing: 14) {
                Button {
                    oauthService.startAuthorizationFlow()
                } label: {
                    HStack(spacing: 10) {
                        if oauthService.isAuthenticating {
                            ProgressView()
                                .scaleEffect(0.8)
                                .tint(.white)
                        } else {
                            Image(systemName: "person.crop.circle.badge.checkmark")
                                .font(.title2)
                        }

                        Text(oauthService.isAuthenticating ? "Открываем SuperJob..." : "Продолжить через SuperJob")
                            .font(.headline)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.superJobGreen)
                    .cornerRadius(12)
                }
                .disabled(oauthService.isAuthenticating)
                .padding(.horizontal)

                if let error = oauthService.authenticationError {
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }

                Text("Пароль остается на стороне SuperJob. Приложение получает только OAuth-токен для резюме, вакансий и откликов.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            Spacer()
        }
        .padding()
        .background(Color(.systemBackground))
    }
}

private extension Color {
    static let superJobGreen = Color(red: 0.02, green: 0.66, blue: 0.49)
}

// MARK: - Preview

struct AuthenticationView_Previews: PreviewProvider {
    static var previews: some View {
        AuthenticationView()
            .environmentObject(OAuthService.shared)
            .preferredColorScheme(.light)
    }
}
