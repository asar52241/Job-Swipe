//
//  VacancyDetailFullScreen.swift
//  Job Swipe
//

import SwiftUI

struct VacancyDetailFullScreen: View {
    let job: Job
    let isFavorited: Bool
    let onDislike: () -> Void
    let onLike: () -> Void
    let onFavorite: () -> Void
    let onDismiss: () -> Void

    @State private var dragOffset: CGSize = .zero
    @State private var isDragging: Bool = false
    @State private var fullJobDetails: Job?
    @State private var isLoadingDetails: Bool = false
    @State private var loadError: String?
    @State private var isJobDeleted: Bool = false
    @State private var showNetworkError: Bool = false
    @State private var tab: DetailTab = .overview

    private let dismissThreshold: CGFloat = 120

    private var displayedJob: Job { fullJobDetails ?? job }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                salaryHero
                titleAndCompany
                specStrip
                tabsBar
                tabContent
                if isJobDeleted { deletedBanner }
                if let error = loadError, !isJobDeleted { errorBanner(error) }
                if isLoadingDetails { loadingRow }
            }
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .offset(y: dragOffset.height)
        .gesture(dismissGesture)
        .background(NeonTheme.bg.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) { topNavRow }
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomCTA }
        .preferredColorScheme(.dark)
        .task { await loadFullJobDetails() }
        .alert("Нет подключения к интернету", isPresented: $showNetworkError) {
            Button("Закрыть") { onDismiss() }
        } message: {
            Text("Для просмотра вакансии требуется подключение к интернету.")
        }
    }

    // MARK: - Top nav

    private var topNavRow: some View {
        HStack {
            navButton(systemName: "arrow.left", action: onDismiss)
            Spacer()
            navButton(systemName: "ellipsis", action: {})
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            LinearGradient(
                colors: [NeonTheme.bg, NeonTheme.bg.opacity(0.92), NeonTheme.bg.opacity(0)],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea(edges: .top)
        )
    }

    private func navButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(NeonTheme.text)
                .frame(width: 36, height: 36)
                .background(NeonTheme.surface)
                .clipShape(Circle())
                .overlay(Circle().stroke(NeonTheme.border, lineWidth: 1))
        }
    }

    // MARK: - Salary hero

    private var salaryHero: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(
                colors: [NeonTheme.accent, NeonTheme.accentDark],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )

            GeometryReader { geo in
                Canvas { ctx, size in
                    let step: CGFloat = 20
                    var x: CGFloat = 0
                    while x <= size.width {
                        ctx.stroke(Path { p in p.move(to: .init(x: x, y: 0)); p.addLine(to: .init(x: x, y: size.height)) },
                                   with: .color(.black.opacity(0.04)), lineWidth: 1)
                        x += step
                    }
                    var y: CGFloat = 0
                    while y <= size.height {
                        ctx.stroke(Path { p in p.move(to: .init(x: 0, y: y)); p.addLine(to: .init(x: size.width, y: y)) },
                                   with: .color(.black.opacity(0.04)), lineWidth: 1)
                        y += step
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }

            VStack(alignment: .leading, spacing: 10) {
                if isNewJob {
                    Text("NEW")
                        .font(.system(size: 9, weight: .heavy))
                        .kerning(0.9)
                        .foregroundColor(NeonTheme.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(NeonTheme.accentText)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                Text(displayedJob.salary)
                    .font(.system(size: 36, weight: .heavy))
                    .foregroundColor(NeonTheme.accentText)
                    .kerning(-1.4)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 22)
        }
        .frame(minHeight: 120)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .padding(.horizontal, 16)
    }

    // MARK: - Title + company

    private var titleAndCompany: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(displayedJob.title)
                .font(.system(size: 28, weight: .heavy))
                .foregroundColor(NeonTheme.text)
                .kerning(-1.0)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                companyAvatar
                VStack(alignment: .leading, spacing: 1) {
                    Text(displayedJob.company)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(NeonTheme.text)
                        .lineLimit(1)
                    if !relativeAgo.isEmpty {
                        Text(relativeAgo)
                            .font(.system(size: 11))
                            .foregroundColor(NeonTheme.muted)
                    }
                }
            }
        }
        .padding(.horizontal, 22)
    }

    private var companyAvatar: some View {
        Group {
            if let logo = displayedJob.companyLogo, let url = URL(string: logo) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let img): img.resizable().aspectRatio(contentMode: .fill)
                    default: companyAvatarInitial
                    }
                }
            } else {
                companyAvatarInitial
            }
        }
        .frame(width: 36, height: 36)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var companyAvatarInitial: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10).fill(NeonTheme.surface2)
            Text(String(displayedJob.company.prefix(1)).uppercased())
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(NeonTheme.text)
        }
    }

    // MARK: - Spec strip

    private var specStrip: some View {
        HStack(spacing: 0) {
            specCell(label: "Город",  value: displayedJob.location)
            specDivider
            specCell(label: "Формат", value: displayedJob.workFormat ?? "—")
            specDivider
            specCell(label: "Опыт",   value: displayedJob.experience ?? "—")
            specDivider
            specCell(label: "График", value: displayedJob.workScheduleByDays ?? displayedJob.schedule ?? "—")
        }
        .padding(.vertical, 12)
        .background(NeonTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(NeonTheme.border, lineWidth: 1))
        .padding(.horizontal, 16)
    }

    private var specDivider: some View {
        Rectangle().fill(NeonTheme.border).frame(width: 1, height: 32)
    }

    private func specCell(label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(label.uppercased())
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(NeonTheme.muted)
                .kerning(0.9)
            Text(value)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(NeonTheme.text)
                .kerning(-0.2)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
    }

    // MARK: - Tabs

    private var tabsBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(DetailTab.allCases) { t in
                    tabButton(t)
                }
                Spacer()
            }
            .padding(.horizontal, 22)
            Rectangle().fill(NeonTheme.border).frame(height: 1)
                .padding(.horizontal, 0)
        }
    }

    @ViewBuilder
    private func tabButton(_ t: DetailTab) -> some View {
        let isActive = tab == t
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { tab = t }
        } label: {
            VStack(spacing: 6) {
                Text(t.label)
                    .font(.system(size: 13, weight: isActive ? .bold : .medium))
                    .foregroundColor(isActive ? NeonTheme.text : NeonTheme.muted)
                    .padding(.horizontal, 4)
                    .padding(.top, 10)
                    .padding(.bottom, 8)
                Rectangle()
                    .fill(isActive ? NeonTheme.accent : Color.clear)
                    .frame(height: 2)
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 10)
    }

    // MARK: - Tab content

    @ViewBuilder
    private var tabContent: some View {
        switch tab {
        case .overview: overviewContent
        case .reqs: requirementsContent
        case .company: companyContent
        }
    }

    private var overviewContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            if !displayedJob.description.isEmpty {
                Text(displayedJob.description)
                    .font(.system(size: 14))
                    .foregroundColor(NeonTheme.text)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if !displayedJob.responsibilities.isEmpty {
                section(label: "Чем предстоит заниматься") {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(displayedJob.responsibilities, id: \.self) { item in
                            HStack(alignment: .top, spacing: 10) {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(NeonTheme.accent)
                                    .frame(width: 6, height: 6)
                                    .padding(.top, 8)
                                Text(item)
                                    .font(.system(size: 13.5))
                                    .foregroundColor(NeonTheme.text)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }
            }

        }
        .padding(.horizontal, 22)
    }

    private var requirementsContent: some View {
        section(label: "Что от вас ждут") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(displayedJob.requirements.enumerated()), id: \.offset) { index, req in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(index + 1)")
                            .font(.system(size: 12, weight: .heavy, design: .monospaced))
                            .foregroundColor(NeonTheme.accent)
                            .frame(width: 22, height: 22)
                            .background(NeonTheme.accent.opacity(0.13))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(NeonTheme.accent.opacity(0.27), lineWidth: 1))
                        Text(req)
                            .font(.system(size: 13.5))
                            .foregroundColor(NeonTheme.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, 10)
                    if index < displayedJob.requirements.count - 1 {
                        Rectangle().fill(NeonTheme.border).frame(height: 1)
                    }
                }
                if displayedJob.requirements.isEmpty {
                    Text("Требования не указаны")
                        .font(.system(size: 13))
                        .foregroundColor(NeonTheme.muted)
                        .padding(.vertical, 10)
                }
            }
        }
        .padding(.horizontal, 22)
    }

    private var companyContent: some View {
        section(label: "О компании") {
            VStack(alignment: .leading, spacing: 12) {
                Text(displayedJob.companyDescription.isEmpty ? "Описание компании пока не добавлено." : displayedJob.companyDescription)
                    .font(.system(size: 13.5))
                    .foregroundColor(NeonTheme.text)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
            .background(NeonTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(NeonTheme.border, lineWidth: 1))
        }
        .padding(.horizontal, 22)
    }

    @ViewBuilder
    private func section<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(label.uppercased())
                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                .foregroundColor(NeonTheme.muted)
                .kerning(1.0)
            content()
        }
    }

    // MARK: - Banners

    private var deletedBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title3)
                .foregroundColor(NeonTheme.passRed)
            VStack(alignment: .leading, spacing: 2) {
                Text("Вакансия больше не доступна")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(NeonTheme.text)
                Text("Удалена или архивирована работодателем")
                    .font(.system(size: 12))
                    .foregroundColor(NeonTheme.muted)
            }
            Spacer()
        }
        .padding(14)
        .background(NeonTheme.passRed.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(NeonTheme.passRed.opacity(0.3), lineWidth: 1))
        .padding(.horizontal, 22)
    }

    private func errorBanner(_ msg: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.title3)
                .foregroundColor(NeonTheme.favGold)
            VStack(alignment: .leading, spacing: 2) {
                Text("Не удалось загрузить полную информацию")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(NeonTheme.text)
                Text(msg)
                    .font(.system(size: 12))
                    .foregroundColor(NeonTheme.muted)
            }
            Spacer()
        }
        .padding(14)
        .background(NeonTheme.favGold.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(NeonTheme.favGold.opacity(0.3), lineWidth: 1))
        .padding(.horizontal, 22)
    }

    private var loadingRow: some View {
        HStack {
            Spacer()
            VStack(spacing: 8) {
                ProgressView().tint(NeonTheme.accent)
                Text("Загружаем детали…")
                    .font(.system(size: 11))
                    .foregroundColor(NeonTheme.muted)
            }
            Spacer()
        }
        .padding(.vertical, 16)
    }

    // MARK: - Bottom CTA

    private var bottomCTA: some View {
        HStack(spacing: 10) {
            Button { onFavorite() } label: {
                Image(systemName: isFavorited ? "star.fill" : "star")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(NeonTheme.favGold)
                    .frame(width: 52, height: 52)
                    .background(NeonTheme.surface)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(NeonTheme.border, lineWidth: 1))
            }
            Button { onLike() } label: {
                HStack(spacing: 8) {
                    Text("Откликнуться")
                        .font(.system(size: 15, weight: .heavy))
                        .kerning(-0.3)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundColor(NeonTheme.accentText)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(NeonTheme.accent)
                .clipShape(Capsule())
                .shadow(color: NeonTheme.accent.opacity(0.32), radius: 22, x: 0, y: 10)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(
            LinearGradient(
                colors: [NeonTheme.bg.opacity(0), NeonTheme.bg.opacity(0.95), NeonTheme.bg],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: - Drag dismiss

    private var dismissGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                if value.translation.height > 0 {
                    dragOffset = CGSize(width: 0, height: value.translation.height)
                    isDragging = true
                }
            }
            .onEnded { value in
                let translation = value.translation.height
                let velocity = value.velocity.height
                if translation > dismissThreshold || velocity > 300 {
                    withAnimation(.easeOut(duration: 0.3)) {
                        dragOffset = CGSize(width: 0, height: UIScreen.main.bounds.height)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { onDismiss() }
                } else {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        dragOffset = .zero
                        isDragging = false
                    }
                }
            }
    }

    // MARK: - Helpers

    private var isNewJob: Bool {
        guard let str = displayedJob.postedDate, let date = DateUtility.parseISODate(str) else { return false }
        return DateUtility.isNewJob(date)
    }

    private var relativeAgo: String {
        guard let str = displayedJob.postedDate, let date = DateUtility.parseISODate(str) else { return "" }
        return DateUtility.relativeTimeString(from: date)
    }

    // MARK: - Async load

    private func loadFullJobDetails() async {
        guard fullJobDetails == nil else { return }
        isLoadingDetails = true
        loadError = nil
        isJobDeleted = false
        showNetworkError = false

        do {
            let jobDetail = try await APIService.shared.getJobDetails(id: job.id)
            let fullJob = JobDataAdapter.shared.convertJobDetail(jobDetail)
            await MainActor.run {
                self.fullJobDetails = fullJob
                self.isLoadingDetails = false
            }
        } catch let error as APIError {
            await MainActor.run {
                self.isLoadingDetails = false
                switch error {
                case .notFound:
                    self.isJobDeleted = true
                    self.loadError = "Вакансия была удалена или архивирована"
                case .networkError:
                    self.showNetworkError = true
                    self.loadError = "Отсутствует подключение к интернету"
                case .authenticationRequired, .authenticationFailed:
                    self.loadError = "Требуется повторная авторизация"
                case .rateLimitExceeded:
                    self.loadError = "Превышен лимит запросов. Попробуйте позже"
                default:
                    self.loadError = error.localizedDescription
                }
            }
        } catch {
            await MainActor.run {
                self.loadError = error.localizedDescription
                self.isLoadingDetails = false
            }
        }
    }
}

// MARK: - Detail tabs

enum DetailTab: CaseIterable, Identifiable {
    case overview, reqs, company
    var id: Self { self }
    var label: String {
        switch self {
        case .overview: return "Описание"
        case .reqs: return "Требования"
        case .company: return "Компания"
        }
    }
}

#Preview {
    VacancyDetailFullScreen(
        job: Job(
            id: "preview-001",
            title: "Senior iOS Developer",
            company: "Yandex",
            location: "Москва",
            salary: "280k–380k ₽",
            description: "Ищем продуктового разработчика в команду Поиска. Работа над основными сценариями использования.",
            companyDescription: "Yandex — технологическая компания. Поиск, Карты, Маркет, Такси и десятки других сервисов.",
            requirements: ["Swift", "SwiftUI", "Combine", "UIKit", "REST API", "Core Data"],
            responsibilities: ["Разработка фич", "Code review", "Архитектурные решения"],
            experience: "От 3 до 6 лет",
            workFormat: "Гибрид",
            workScheduleByDays: "5/2"
        ),
        isFavorited: false,
        onDislike: {},
        onLike: {},
        onFavorite: {},
        onDismiss: {}
    )
}
