//
//  ProfileView.swift
//  Job Swipe
//

import SwiftUI

struct ProfileView: View {
    @StateObject private var jobViewModel = JobViewModel()
    @StateObject private var profileViewModel = ProfileViewModel()
    @StateObject private var resumeViewModel = ResumeViewModel()
    @EnvironmentObject private var oauthService: OAuthService
    @EnvironmentObject private var themeManager: ThemeManager

    var body: some View {
        NavigationView {
            ZStack {
                NeonTheme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 0) {
                        header
                            .padding(.horizontal, 18)
                            .padding(.top, 8)
                            .padding(.bottom, 16)

                        userCard
                            .padding(.horizontal, 16)
                            .padding(.bottom, 14)

                        if !skills.isEmpty {
                            stackSection
                        }

                        resumeCTA
                            .padding(.horizontal, 16)
                            .padding(.bottom, 18)

                        sectionList
                            .padding(.horizontal, 16)

                        if oauthService.isAuthenticated {
                            logoutButton
                                .padding(.horizontal, 16)
                                .padding(.top, 18)
                        } else {
                            loginButton
                                .padding(.horizontal, 16)
                                .padding(.top, 18)
                        }

                        Text("HIRELY · v1.0.0")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(NeonTheme.muted.opacity(0.6))
                            .kerning(0.8)
                            .padding(.top, 10)
                            .padding(.bottom, 32)
                    }
                }
                .scrollIndicators(.hidden)
                .refreshable {
                    profileViewModel.refresh()
                    resumeViewModel.refreshResumes()
                }
            }
            .navigationBarHidden(true)
        }
        .navigationViewStyle(.stack)
    }

    // MARK: - Derived state

    private var selectedResume: Resume? { resumeViewModel.selectedResume }

    /// Position title lives on the green resume card; here we only show
    /// guidance for the states where no resume is selected.
    private var subtitle: String {
        if selectedResume?.title?.isEmpty == false { return "" }
        if oauthService.isAuthenticated { return "Резюме не выбрано" }
        return "Войдите, чтобы загрузить резюме"
    }

    private var isOpenToOffers: Bool { selectedResume?.isPublished == true }

    private var skills: [String] {
        guard let resume = selectedResume, let skillSet = resume.skillSet else { return [] }
        switch skillSet {
        case .stringArray(let arr): return arr
        case .objectArray(let arr): return arr.map { $0.name }
        }
    }

    /// Simple completion based on filled profile + selected-resume fields.
    private var completion: Double {
        var score = 0.0
        var total = 0.0
        let p = profileViewModel.userProfile
        total += 4
        if !(p?.firstName ?? "").isEmpty { score += 1 }
        if !(p?.lastName ?? "").isEmpty { score += 1 }
        if !(p?.email ?? "").isEmpty { score += 1 }
        if !(p?.phone ?? "").isEmpty { score += 1 }
        let r = selectedResume
        total += 3
        if !(r?.title ?? "").isEmpty { score += 1 }
        if r?.experience != nil { score += 1 }
        if r?.isPublished == true { score += 1 }
        return total > 0 ? min(1, score / total) : 0
    }

    private var resumeUpdatedText: String {
        guard let resume = selectedResume else { return "—" }
        return "обновлено · \(resume.formattedUpdatedDate)"
    }

    // MARK: - Header

    private var header: some View {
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

    // MARK: - User card

    private var userCard: some View {
        HStack(alignment: .center, spacing: 14) {
            avatar
            VStack(alignment: .leading, spacing: 2) {
                Text(profileViewModel.displayName)
                    .font(.system(size: 19, weight: .heavy))
                    .foregroundColor(NeonTheme.text)
                    .kerning(-0.4)
                    .lineLimit(1)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 13))
                        .foregroundColor(NeonTheme.muted)
                        .lineLimit(1)
                }
                statusBadge
                    .padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .background(NeonTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(NeonTheme.border, lineWidth: 1))
    }

    private var avatar: some View {
        ZStack {
            Circle()
                .stroke(NeonTheme.surface2, lineWidth: 3)
            Circle()
                .trim(from: 0, to: max(0.001, completion))
                .stroke(NeonTheme.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle()
                .fill(NeonTheme.passRed)
                .padding(6)
            Text(profileViewModel.initials)
                .font(.system(size: 22, weight: .heavy))
                .foregroundColor(.white)
                .kerning(-0.5)
        }
        .frame(width: 72, height: 72)
        .animation(.easeInOut(duration: 0.3), value: completion)
    }

    @ViewBuilder
    private var statusBadge: some View {
        if !oauthService.isAuthenticated {
            badge(text: "НЕ АВТОРИЗОВАН", color: NeonTheme.passRed)
        } else if isOpenToOffers {
            badge(text: "ОТКРЫТ К ПРЕДЛОЖЕНИЯМ", color: NeonTheme.accent)
        } else if selectedResume != nil {
            badge(text: "РЕЗЮМЕ СКРЫТО", color: NeonTheme.favGold)
        } else {
            badge(text: "РЕЗЮМЕ НЕ ВЫБРАНО", color: NeonTheme.muted)
        }
    }

    private func badge(text: String, color: Color) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
            Text(text)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(color)
                .kerning(0.4)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(color.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    // MARK: - Stack chips

    private var stackSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("СТЕК И НАВЫКИ")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(NeonTheme.muted)
                .kerning(0.8)
                .padding(.horizontal, 18)

            FlowLayout(spacing: 6) {
                ForEach(skills, id: \.self) { skill in
                    Text(skill)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(NeonTheme.text)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .overlay(Capsule().stroke(NeonTheme.border, lineWidth: 1))
                }
            }
            .padding(.horizontal, 18)
        }
        .padding(.bottom, 18)
    }

    // MARK: - Resume CTA

    private var resumeCTA: some View {
        NavigationLink(destination: ResumeView()) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("RESUME · SUPERJOB")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(Color(hex: "0C100E").opacity(0.6))
                        .kerning(0.8)
                    Text(selectedResume?.title ?? "Выберите резюме")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Color(hex: "0C100E"))
                        .kerning(-0.3)
                        .lineLimit(1)
                    Text(resumeUpdatedText)
                        .font(.system(size: 11))
                        .foregroundColor(Color(hex: "0C100E").opacity(0.7))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Text("Открыть →")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(NeonTheme.accent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color(hex: "0C100E"))
                    .clipShape(Capsule())
            }
            .padding(16)
            .background(
                LinearGradient(
                    colors: [NeonTheme.accent, NeonTheme.accentDark],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                Canvas { ctx, size in
                    let step: CGFloat = 20
                    var x: CGFloat = 0
                    while x <= size.width {
                        var p = Path(); p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height))
                        ctx.stroke(p, with: .color(.black.opacity(0.04)), lineWidth: 1)
                        x += step
                    }
                    var y: CGFloat = 0
                    while y <= size.height {
                        var p = Path(); p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y))
                        ctx.stroke(p, with: .color(.black.opacity(0.04)), lineWidth: 1)
                        y += step
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .allowsHitTesting(false)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Section list

    private var sectionList: some View {
        VStack(spacing: 0) {
            Menu {
                Picker("Тема", selection: themeBinding) {
                    ForEach(AppTheme.allCases, id: \.self) { t in
                        Label(t.label, systemImage: t.icon).tag(t)
                    }
                }
            } label: {
                sectionRow(
                    icon: themeManager.theme.icon,
                    label: "Тема",
                    sub: themeManager.theme.label,
                    trailing: .menu
                )
            }
            .buttonStyle(.plain)
            divider

            sectionRow(
                icon: "envelope.fill",
                label: "Email",
                sub: profileViewModel.userProfile?.email ?? "—",
                trailing: .none
            )
            divider

            sectionRow(
                icon: "phone.fill",
                label: "Телефон",
                sub: profileViewModel.userProfile?.phone?.isEmpty == false
                    ? profileViewModel.userProfile?.phone ?? "—"
                    : "—",
                trailing: .none
            )
        }
        .background(NeonTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(NeonTheme.border, lineWidth: 1))
    }

    private var divider: some View {
        Rectangle()
            .fill(NeonTheme.border)
            .frame(height: 1)
            .padding(.leading, 66)
    }

    private var themeBinding: Binding<AppTheme> {
        Binding(get: { themeManager.theme }, set: { themeManager.theme = $0 })
    }

    private enum RowTrailing { case chevron, menu, none }

    @ViewBuilder
    private func sectionRow(icon: String, label: String, sub: String, trailing: RowTrailing) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(NeonTheme.surface2)
                    .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .font(.system(size: 16))
                    .foregroundColor(NeonTheme.text)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(NeonTheme.text)
                    .kerning(-0.2)
                if !sub.isEmpty {
                    Text(sub)
                        .font(.system(size: 12))
                        .foregroundColor(NeonTheme.muted)
                        .lineLimit(1)
                }
            }
            Spacer()
            switch trailing {
            case .chevron:
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(NeonTheme.muted)
            case .menu:
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(NeonTheme.muted)
            case .none:
                EmptyView()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }

    // MARK: - Logout / Login

    private var logoutButton: some View {
        Button { jobViewModel.logout() } label: {
            Text("Выйти из аккаунта")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(NeonTheme.passRed)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(NeonTheme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var loginButton: some View {
        Button { oauthService.startAuthorizationFlow() } label: {
            Text("Войти через SuperJob")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(NeonTheme.accentText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(NeonTheme.accent)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    ProfileView()
        .environmentObject(OAuthService.shared)
        .environmentObject(ThemeManager())
}
