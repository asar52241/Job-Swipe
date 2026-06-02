import SwiftUI
import SafariServices

struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

struct IdentifiedURL: Identifiable {
    let id = UUID()
    let url: URL
}

struct ExternalApplyPrompt: Identifiable {
    let id = UUID()
    let jobTitle: String
    let company: String
    let url: URL

    init?(job: Job, candidateUrl: String?) {
        let raw = (candidateUrl ?? job.externalApplyUrl ?? job.superJobUrl)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let raw, !raw.isEmpty, let url = URL(string: raw) else { return nil }
        self.jobTitle = job.title
        self.company = job.company
        self.url = url
    }
}

struct ExternalApplySheet: View {
    let prompt: ExternalApplyPrompt
    let onOpen: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "doc.text.fill")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(NeonTheme.accent)
                .padding(.top, 28)

            VStack(spacing: 8) {
                Text("Анкета у работодателя")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                Text("Компания «\(prompt.company)» принимает отклики только через свою анкету. Откройте форму и заполните её, чтобы откликнуться на «\(prompt.jobTitle)».")
                    .font(.callout)
                    .foregroundStyle(Color.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            Spacer(minLength: 0)

            VStack(spacing: 12) {
                Button(action: onOpen) {
                    Text("Заполнить анкету")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(NeonTheme.accent)
                        .foregroundStyle(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }

                Button(action: onCancel) {
                    Text("Позже")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(Color.white.opacity(0.7))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
    }
}
