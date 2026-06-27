//
//  ResumeView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import SwiftUI

struct ResumeView: View {
    @StateObject private var resumeViewModel = ResumeViewModel()
    @EnvironmentObject private var oauthService: OAuthService
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            NeonTheme.bg.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    header

                    if resumeViewModel.isLoading {
                        loadingView
                    } else if !resumeViewModel.isAuthenticated {
                        notAuthenticatedView
                    } else if resumeViewModel.hasResumes {
                        resumeListView
                    } else {
                        emptyStateView
                    }
                }
                .padding(.bottom, 28)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .refreshable {
            resumeViewModel.refreshResumes()
        }
        .alert("Ошибка", isPresented: .constant(resumeViewModel.errorMessage != nil)) {
            Button("OK") {
                resumeViewModel.clearError()
            }
        } message: {
            if let errorMessage = resumeViewModel.errorMessage {
                Text(errorMessage)
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 13) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "arrow.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(NeonTheme.text)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(NeonTheme.surface))
                    .overlay(Circle().stroke(NeonTheme.border, lineWidth: 1))
                    .shadow(color: .black.opacity(0.25), radius: 8, x: 0, y: 6)
            }
            .buttonStyle(.plain)

            Text("Резюме")
                .font(.system(size: 26, weight: .heavy))
                .kerning(-1)
                .foregroundColor(NeonTheme.text)

            Spacer(minLength: 0)

            Image(systemName: "bolt.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(NeonTheme.accentText)
                .frame(width: 28, height: 28)
                .background(RoundedRectangle(cornerRadius: 9).fill(NeonTheme.accent))
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
    }

    // MARK: - States

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .tint(NeonTheme.accent)
                .scaleEffect(1.4)
            Text("Загрузка резюме...")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(NeonTheme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 120)
    }

    private var notAuthenticatedView: some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 52))
                .foregroundColor(NeonTheme.coral)
            Text("Не авторизован")
                .font(.system(size: 22, weight: .heavy))
                .foregroundColor(NeonTheme.text)
            Text("Для просмотра резюме необходимо войти в аккаунт SuperJob")
                .font(.system(size: 15))
                .foregroundColor(NeonTheme.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 100)
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            superJobCard

            VStack(spacing: 12) {
                Image(systemName: "doc.badge.plus")
                    .font(.system(size: 52))
                    .foregroundColor(NeonTheme.mutedDim)
                Text("У вас пока нет резюме")
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundColor(NeonTheme.text)
                Text("Создайте резюме на SuperJob, чтобы получать подходящие вакансии и отправлять отклики")
                    .font(.system(size: 15))
                    .foregroundColor(NeonTheme.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            .padding(.top, 40)
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
    }

    // MARK: - List

    private var resumeListView: some View {
        VStack(spacing: 14) {
            superJobCard

            ForEach(resumeViewModel.resumes) { resume in
                NeonResumeCard(
                    resume: resume,
                    isSelected: resumeViewModel.isSelected(resume),
                    onSelect: { resumeViewModel.selectResume(resume) }
                )
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
    }

    private var superJobCard: some View {
        Button {
            openSuperJobResumePage()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "arrow.up.forward.square")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(NeonTheme.text)
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 13).fill(NeonTheme.surface2))
                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(NeonTheme.border, lineWidth: 1))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Создать или редактировать")
                        .font(.system(size: 15, weight: .bold))
                        .kerning(-0.3)
                        .foregroundColor(NeonTheme.text)
                    Text("Откроется SuperJob.ru")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(NeonTheme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(NeonTheme.accent)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(RoundedRectangle(cornerRadius: NeonTheme.cardRadius).fill(NeonTheme.surface))
            .overlay(RoundedRectangle(cornerRadius: NeonTheme.cardRadius).stroke(NeonTheme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func openSuperJobResumePage() {
        if let url = URL(string: "https://www.superjob.ru/resume/") {
            openURL(url)
        }
    }
}

// MARK: - Neon Resume Card

struct NeonResumeCard: View {
    let resume: Resume
    let isSelected: Bool
    let onSelect: () -> Void

    private var radius: CGFloat { NeonTheme.cardRadius }

    var body: some View {
        VStack(spacing: 0) {
            banner
            body_
        }
        .background(RoundedRectangle(cornerRadius: radius).fill(NeonTheme.surface))
        .overlay(
            RoundedRectangle(cornerRadius: radius)
                .stroke(isSelected ? Color.clear : NeonTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: radius))
        .shadow(color: isSelected ? NeonTheme.accent.opacity(0.12) : .black.opacity(0.25),
                radius: isSelected ? 22 : 16, x: 0, y: isSelected ? 14 : 10)
    }

    private var banner: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(isSelected ? "Активное резюме" : "Резюме")
                .font(.system(size: 11, weight: .bold))
                .textCase(.uppercase)
                .kerning(0.4)
                .foregroundColor(isSelected ? NeonTheme.accentText.opacity(0.55) : NeonTheme.mutedDim)

            Text(resume.title ?? "Без названия")
                .font(.system(size: 22, weight: .heavy))
                .kerning(-0.8)
                .foregroundColor(isSelected ? NeonTheme.accentText : NeonTheme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 18)
        .background(bannerBackground)
    }

    @ViewBuilder
    private var bannerBackground: some View {
        if isSelected {
            LinearGradient(
                colors: [Color(hex: "B7FF45"), NeonTheme.accent, Color(hex: "8BE800")],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        } else {
            NeonTheme.surface
        }
    }

    private var body_: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Meta chips
            FlowChips(chips: chips)

            // Access status
            HStack(spacing: 9) {
                Circle()
                    .fill(resume.isPublished == true ? NeonTheme.accent : NeonTheme.mutedDim)
                    .frame(width: 8, height: 8)
                Text(resume.statusText)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(resume.isPublished == true ? NeonTheme.accent : NeonTheme.muted)
            }

            // Action
            if isSelected {
                HStack(spacing: 9) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                    Text("Активно сейчас")
                }
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(NeonTheme.muted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(NeonTheme.border, lineWidth: 1))
            } else {
                Button(action: onSelect) {
                    Text("Сделать активным")
                        .font(.system(size: 15, weight: .bold))
                        .kerning(-0.2)
                        .foregroundColor(NeonTheme.accentText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(RoundedRectangle(cornerRadius: 14).fill(NeonTheme.accent))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 20)
    }

    private var chips: [Chip] {
        var result: [Chip] = []
        if let city = resume.area?.name {
            result.append(Chip(icon: "location", text: city))
        }
        result.append(Chip(icon: "calendar", text: "Обновлено \(resume.formattedUpdatedDate)"))
        if let exp = resume.experience?.title {
            result.append(Chip(icon: "briefcase", text: exp))
        }
        return result
    }
}

// MARK: - Chips

struct Chip: Identifiable {
    let id = UUID()
    let icon: String
    let text: String
}

/// Wrapping row of meta chips, matching the mockup's flex-wrap layout.
struct FlowChips: View {
    let chips: [Chip]

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(chips) { chip in
                HStack(spacing: 6) {
                    Image(systemName: chip.icon)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(NeonTheme.muted)
                    Text(chip.text)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(NeonTheme.text)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(NeonTheme.border, lineWidth: 1))
            }
        }
    }
}

// FlowLayout reused from JobCardView.swift.

// MARK: - Preview

#Preview {
    ResumeView()
        .environmentObject(OAuthService.shared)
}
