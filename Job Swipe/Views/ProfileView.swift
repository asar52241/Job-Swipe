//
//  ProfileView.swift
//  Job Swipe
//

import SwiftUI

struct ProfileView: View {
    @StateObject private var jobViewModel = JobViewModel()
    @EnvironmentObject private var oauthService: OAuthService
    @EnvironmentObject private var themeManager: ThemeManager

    var body: some View {
        NavigationView {
            ZStack {
                NeonTheme.bg.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 0) {
                        neonHeader
                            .padding(.horizontal, 18)
                            .padding(.top, 8)
                            .padding(.bottom, 20)

                        settingsSection {
                            authRow
                        }
                        .padding(.bottom, 12)

                        settingsSection {
                            resumeRow
                            dividerRow
                            refreshRow
                            if oauthService.isAuthenticated {
                                dividerRow
                                logoutRow
                            }
                        }
                        .padding(.bottom, 12)

                        settingsSection {
                            themeRow
                        }
                        .padding(.bottom, 32)

                        Text("HIRELY · v1.0.0")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(NeonTheme.muted.opacity(0.6))
                            .kerning(0.8)
                            .padding(.bottom, 20)
                    }
                    .padding(.horizontal, 16)
                }
                .scrollIndicators(.hidden)
            }
            .navigationBarHidden(true)
        }
        .navigationViewStyle(.stack)
    }

    // MARK: - Header

    private var neonHeader: some View {
        HStack {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(NeonTheme.accent)
                        .frame(width: 28, height: 28)
                    Image(systemName: "person.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(NeonTheme.accentText)
                }
                Text("Профиль")
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundColor(NeonTheme.text)
                    .kerning(-0.7)
            }
            Spacer()
        }
    }

    // MARK: - Rows

    private var authRow: some View {
        HStack(spacing: 12) {
            Image(systemName: oauthService.isAuthenticated ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 18))
                .foregroundColor(oauthService.isAuthenticated ? NeonTheme.accent : NeonTheme.favGold)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text("SuperJob")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(NeonTheme.text)
                Text(oauthService.isAuthenticated ? "Авторизован" : "Не авторизован")
                    .font(.system(size: 13))
                    .foregroundColor(NeonTheme.muted)
            }
            Spacer()
            if oauthService.isAuthenticated {
                Circle().fill(NeonTheme.accent).frame(width: 8, height: 8)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var resumeRow: some View {
        NavigationLink(destination: ResumeView()) {
            rowContent(icon: "doc.text.fill", label: "Резюме")
        }
    }

    private var refreshRow: some View {
        Button { jobViewModel.refreshJobs() } label: {
            rowContent(icon: "arrow.clockwise", label: "Обновить вакансии")
        }
        .buttonStyle(.plain)
    }

    private var logoutRow: some View {
        Button { jobViewModel.logout() } label: {
            HStack(spacing: 12) {
                Image(systemName: "rectangle.portrait.and.arrow.right")
                    .font(.system(size: 16))
                    .foregroundColor(NeonTheme.passRed)
                    .frame(width: 32)
                Text("Выйти из аккаунта")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(NeonTheme.passRed)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
    }

    private var themeRow: some View {
        HStack(spacing: 12) {
            Image(systemName: themeManager.isDark ? "moon.fill" : "sun.max.fill")
                .font(.system(size: 16))
                .foregroundColor(themeManager.isDark ? NeonTheme.accent : NeonTheme.favGold)
                .frame(width: 32)
            Text("Тёмная тема")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(NeonTheme.text)
            Spacer()
            Toggle("", isOn: $themeManager.isDark)
                .labelsHidden()
                .tint(NeonTheme.accent)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private func rowContent(icon: String, label: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(NeonTheme.accent)
                .frame(width: 32)
            Text(label)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(NeonTheme.text)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(NeonTheme.muted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var dividerRow: some View {
        Rectangle()
            .fill(NeonTheme.border)
            .frame(height: 1)
            .padding(.leading, 60)
    }

    @ViewBuilder
    private func settingsSection<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .background(NeonTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(NeonTheme.border, lineWidth: 1))
    }
}

#Preview {
    ProfileView()
        .environmentObject(OAuthService.shared)
        .environmentObject(ThemeManager())
}
