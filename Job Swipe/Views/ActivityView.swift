import SwiftUI

enum ApplicationSegment: CaseIterable {
    case applications, favorites
    var label: String {
        switch self {
        case .applications: return "Отклики"
        case .favorites: return "Избранное"
        }
    }
}

struct ActivityView: View {
    @EnvironmentObject private var oauthService: OAuthService
    @StateObject private var viewModel = ActivityViewModel()
    @StateObject private var favoritesViewModel = FavoritesViewModel()
    @State private var filter: ActivityFilter = .all
    @State private var segment: ApplicationSegment = .applications

    // Apply-from-favorites flow (mirrors SimilarVacanciesView / SwipeView).
    @State private var externalApplyPrompt: ExternalApplyPrompt?
    @State private var externalSafariUrl: IdentifiedURL?
    @State private var appliedJobIds: Set<String> = []
    @State private var submittingJobIds: Set<String> = []
    @State private var applyToastMessage: String?
    @State private var isApplyToastError = false

    var body: some View {
        ZStack {
            NeonTheme.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                neonHeader
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 14)

                segmentPill
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)

                if segment == .applications {
                    applicationsContent
                } else {
                    favoritesContent
                }
            }

            if let applyToastMessage {
                VStack {
                    Spacer()
                    ApplyToastView(text: applyToastMessage, isError: isApplyToastError)
                        .padding(.bottom, 120)
                }
            }

            if segment == .favorites, let pending = favoritesViewModel.pendingUndo {
                VStack {
                    Spacer()
                    FavoriteUndoToast(
                        title: pending.job.title,
                        secondsLeft: favoritesViewModel.undoSecondsLeft,
                        onUndo: {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                                favoritesViewModel.undoRemove()
                            }
                        }
                    )
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8) // tab-bar clearance already reserved by MainTabView's safeAreaInset
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: favoritesViewModel.pendingUndo)
        .toolbar(.hidden, for: .navigationBar)
        .refreshable { await viewModel.loadApplications() }
        .task {
            await viewModel.loadApplications()
            favoritesViewModel.load()
        }
        .sheet(item: $externalApplyPrompt) { prompt in
            ExternalApplySheet(
                prompt: prompt,
                onOpen: {
                    externalSafariUrl = IdentifiedURL(url: prompt.url)
                    externalApplyPrompt = nil
                },
                onCancel: { externalApplyPrompt = nil }
            )
            .presentationDetents([.medium])
        }
        .fullScreenCover(item: $externalSafariUrl) { item in
            SafariView(url: item.url)
                .ignoresSafeArea()
        }
    }

    // MARK: - Segment pill

    private var segmentPill: some View {
        HStack(spacing: 4) {
            ForEach(ApplicationSegment.allCases, id: \.self) { s in
                segmentButton(s, count: count(for: s))
            }
        }
        .padding(4)
        .background(NeonTheme.surface)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(NeonTheme.border, lineWidth: 1))
    }

    private func count(for s: ApplicationSegment) -> Int {
        switch s {
        case .applications: return viewModel.applications.count
        case .favorites: return favoritesViewModel.favorites.count
        }
    }

    @ViewBuilder
    private func segmentButton(_ s: ApplicationSegment, count: Int) -> some View {
        let isActive = segment == s
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { segment = s }
        } label: {
            HStack(spacing: 7) {
                Text(s.label)
                    .font(.system(size: 14, weight: isActive ? .heavy : .semibold))
                    .kerning(-0.2)
                Text("\(count)")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(
                        Capsule().fill(isActive ? NeonTheme.accentText.opacity(0.16) : NeonTheme.surface2)
                    )
                    .foregroundColor(isActive ? NeonTheme.accentText.opacity(0.7) : NeonTheme.muted)
            }
            .foregroundColor(isActive ? NeonTheme.accentText : NeonTheme.muted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(Capsule().fill(isActive ? NeonTheme.accent : Color.clear))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Applications segment

    @ViewBuilder
    private var applicationsContent: some View {
        if viewModel.isLoading && viewModel.applications.isEmpty {
            NeonLoadingView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = viewModel.error, viewModel.applications.isEmpty {
            NeonErrorView(message: error.localizedDescription) {
                Task { await viewModel.loadApplications() }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if viewModel.applications.isEmpty {
            NeonEmptyView { Task { await viewModel.loadApplications() } }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            statsStrip
                .padding(.horizontal, 16)
                .padding(.bottom, 14)

            filterChips
                .padding(.bottom, 14)

            applicationsList
        }
    }

    // MARK: - Favorites segment

    @ViewBuilder
    private var favoritesContent: some View {
        if favoritesViewModel.favorites.isEmpty {
            favoritesEmptyState
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List {
                favoritesSubheader
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 6, trailing: 16))

                ForEach(favoritesViewModel.favorites) { favorite in
                    FavoriteRowView(
                        favorite: favorite,
                        isApplied: appliedJobIds.contains(favorite.id),
                        onApply: { submitApplication(for: favorite.job) }
                    )
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            favoritesViewModel.remove(jobId: favorite.id)
                        } label: {
                            Label("Убрать", systemImage: "xmark")
                        }
                        .tint(NeonTheme.coral)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .environment(\.defaultMinListRowHeight, 0)
        }
    }

    private var favoritesSubheader: some View {
        let n = favoritesViewModel.favorites.count
        return HStack(spacing: 6) {
            Text("Сохранено \(n) \(Self.vacancyWord(n))")
            Text("·").foregroundColor(NeonTheme.mutedDim)
            Text("свайп влево чтобы убрать")
            Spacer()
        }
        .font(.system(size: 12.5, weight: .medium))
        .foregroundColor(NeonTheme.muted)
        .padding(.top, 2)
    }

    private var favoritesEmptyState: some View {
        VStack(spacing: 0) {
            ZStack {
                RoundedRectangle(cornerRadius: 24)
                    .fill(NeonTheme.accent.opacity(0.10))
                    .frame(width: 84, height: 84)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(NeonTheme.accent.opacity(0.24), lineWidth: 1)
                    )
                Image(systemName: "star.fill")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundColor(NeonTheme.accent)
            }
            .padding(.bottom, 22)

            Text("Пока нет избранных вакансий")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(NeonTheme.text)
                .kerning(-0.4)

            Text("Жмите звезду на интересной вакансии в ленте — она появится здесь, чтобы вернуться позже.")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(NeonTheme.muted)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .frame(maxWidth: 260)
                .padding(.top, 8)

            Button {
                NotificationCenter.default.post(name: .switchToSearchTab, object: nil)
            } label: {
                Text("Перейти в ленту")
                    .font(.system(size: 14, weight: .heavy))
                    .kerning(-0.2)
                    .foregroundColor(NeonTheme.accentText)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(NeonTheme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .padding(.top, 22)
        }
        .padding(.horizontal, 36)
    }

    private static func vacancyWord(_ n: Int) -> String {
        let mod10 = n % 10, mod100 = n % 100
        if mod10 == 1 && mod100 != 11 { return "вакансия" }
        if (2...4).contains(mod10) && !(12...14).contains(mod100) { return "вакансии" }
        return "вакансий"
    }

    // MARK: - Apply flow (mirrors SimilarVacanciesView.submitApplication)

    private func submitApplication(for job: Job) {
        guard !submittingJobIds.contains(job.id), !appliedJobIds.contains(job.id) else { return }

        // Questionnaire-gated vacancy with a known external form — skip the API.
        if job.externalApplyUrl != nil {
            if let prompt = ExternalApplyPrompt(job: job, candidateUrl: nil) {
                externalApplyPrompt = prompt
            } else {
                showApplyToast("Эта вакансия требует анкеты на сайте работодателя", isError: true)
            }
            return
        }

        submittingJobIds.insert(job.id)
        Task {
            do {
                _ = try await APIService.shared.applyToJob(vacancyId: job.id, message: nil)
                await MainActor.run {
                    submittingJobIds.remove(job.id)
                    appliedJobIds.insert(job.id)
                    showApplyToast("Отклик отправлен", isError: false)
                }
            } catch APIError.requiresExternalApplication(let url) {
                await MainActor.run {
                    submittingJobIds.remove(job.id)
                    if let prompt = ExternalApplyPrompt(job: job, candidateUrl: url) {
                        externalApplyPrompt = prompt
                    } else {
                        showApplyToast("Эта вакансия требует анкеты на сайте работодателя", isError: true)
                    }
                }
            } catch {
                await MainActor.run {
                    submittingJobIds.remove(job.id)
                    showApplyToast(error.localizedDescription, isError: true)
                }
            }
        }
    }

    private func showApplyToast(_ message: String, isError: Bool) {
        withAnimation(.easeInOut(duration: 0.25)) {
            applyToastMessage = message
            isApplyToastError = isError
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            withAnimation(.easeInOut(duration: 0.25)) {
                applyToastMessage = nil
                isApplyToastError = false
            }
        }
    }

    // MARK: - Header

    private var neonHeader: some View {
        HStack {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(NeonTheme.accent)
                        .frame(width: 28, height: 28)
                    Image(systemName: "clock.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(NeonTheme.accentText)
                }
                Text("Отклики")
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundColor(NeonTheme.text)
                    .kerning(-0.7)
            }
            Spacer()
            Button {} label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(NeonTheme.text)
                    .frame(width: 36, height: 36)
                    .background(NeonTheme.surface)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(NeonTheme.border, lineWidth: 1))
            }
        }
    }

    // MARK: - Stats

    private var statsStrip: some View {
        HStack(spacing: 0) {
            statCell(value: "\(viewModel.applications.count)", label: "всего", color: NeonTheme.text)
            divider
            statCell(value: "\(viewModel.invitesCount)", label: "приглашений", color: NeonTheme.accent)
            divider
            statCell(value: "\(viewModel.reviewCount)", label: "смотрят", color: NeonTheme.favGold)
            divider
            statCell(value: "\(viewModel.responsePercent)%", label: "отклик", color: NeonTheme.text)
        }
        .padding(.vertical, 14)
        .background(NeonTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(NeonTheme.border, lineWidth: 1))
    }

    private var divider: some View {
        Rectangle().fill(NeonTheme.border).frame(width: 1, height: 32)
    }

    private func statCell(value: String, label: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 22, weight: .heavy, design: .monospaced))
                .foregroundColor(color)
                .kerning(-0.6)
            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(NeonTheme.muted)
                .textCase(.uppercase)
                .kerning(0.6)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Filter Chips

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(ActivityFilter.allCases) { f in
                    filterChip(f)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    @ViewBuilder
    private func filterChip(_ f: ActivityFilter) -> some View {
        let isActive = filter == f
        let count = f.count(in: viewModel.applications)
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { filter = f }
        } label: {
            HStack(spacing: 6) {
                Text(f.label).font(.system(size: 12, weight: isActive ? .bold : .medium))
                Text("\(count)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .opacity(isActive ? 0.6 : 1.0)
                    .foregroundColor(isActive ? NeonTheme.accentText : NeonTheme.muted)
            }
            .foregroundColor(isActive ? NeonTheme.accentText : NeonTheme.text)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(isActive ? NeonTheme.accent : NeonTheme.surface)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(isActive ? NeonTheme.accent : NeonTheme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - List

    private var applicationsList: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(filtered) { application in
                    ApplicationRowView(application: application)
                        .onTapGesture {
                            if let raw = application.url, let url = URL(string: raw) {
                                UIApplication.shared.open(url)
                            }
                        }
                }
                if viewModel.canLoadMore && !viewModel.isLoading {
                    HStack {
                        Spacer()
                        ProgressView()
                            .tint(NeonTheme.accent)
                            .onAppear {
                                Task { await viewModel.loadMoreApplications() }
                            }
                        Spacer()
                    }
                    .padding(.vertical, 12)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
    }

    private var filtered: [Application] {
        filter.apply(to: viewModel.applications)
    }
}

// MARK: - Filter

enum ActivityFilter: CaseIterable, Identifiable {
    case all, active, invites, rejected
    var id: Self { self }
    var label: String {
        switch self {
        case .all: return "Все"
        case .active: return "Активные"
        case .invites: return "Приглашения"
        case .rejected: return "Отказы"
        }
    }
    func count(in items: [Application]) -> Int {
        apply(to: items).count
    }
    func apply(to items: [Application]) -> [Application] {
        switch self {
        case .all: return items
        case .active: return items.filter { $0.status == .invited || $0.status == .viewed || $0.status == .response }
        case .invites: return items.filter { $0.status == .invited || $0.status == .response }
        case .rejected: return items.filter { $0.status == .rejected }
        }
    }
}

// MARK: - Application Row

struct ApplicationRowView: View {
    let application: Application

    var body: some View {
        let style = NeonStatusStyle.style(for: application.status)
        let highlight = application.hasResponse || application.status == .invited || application.status == .response

        VStack(alignment: .leading, spacing: 10) {
            topRow(style: style, highlight: highlight)
            titleSalary
            metaRow(style: style)
            footerRow
        }
        .padding(14)
        .background(NeonTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(highlight ? NeonTheme.accent.opacity(0.34) : NeonTheme.border, lineWidth: 1)
        )
    }

    private func topRow(style: NeonStatusStyle, highlight: Bool) -> some View {
        HStack(spacing: 10) {
            companyLogo
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(application.company)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(NeonTheme.text)
                        .kerning(-0.4)
                        .lineLimit(1)
                    if highlight {
                        Circle()
                            .fill(NeonTheme.accent)
                            .frame(width: 7, height: 7)
                    }
                }
                Text(relativeAgo)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(NeonTheme.muted)
                    .kerning(0.4)
            }
            Spacer()
            statusPill(style: style)
        }
    }

    private var companyLogo: some View {
        Group {
            if let urlStr = application.companyLogoUrl, let url = URL(string: urlStr) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let img):
                        img.resizable().aspectRatio(contentMode: .fill)
                    default:
                        companyInitial
                    }
                }
            } else {
                companyInitial
            }
        }
        .frame(width: 34, height: 34)
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private var companyInitial: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9).fill(NeonTheme.surface2)
            Text(String(application.company.prefix(1)).uppercased())
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(NeonTheme.text)
        }
    }

    private func statusPill(style: NeonStatusStyle) -> some View {
        Text(application.status.displayName)
            .font(.system(size: 10, weight: .heavy))
            .kerning(0.6)
            .textCase(.uppercase)
            .foregroundColor(style.text)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(style.tint)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(style.borderless ? Color.clear : NeonTheme.border, lineWidth: 1)
            )
    }

    private var titleSalary: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(application.jobTitle)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(NeonTheme.text)
                .kerning(-0.5)
                .lineLimit(1)
            if let salary = application.salary {
                Text(salary)
                    .font(.system(size: 16, weight: .bold, design: .monospaced))
                    .foregroundColor(NeonTheme.accent)
                    .kerning(-0.4)
            }
        }
    }

    @ViewBuilder
    private func metaRow(style: NeonStatusStyle) -> some View {
        if application.status != .rejected &&
            (application.hasResponse || application.status == .invited || application.status == .response) {
            HStack(spacing: 8) {
                ZStack {
                    Circle().fill(NeonTheme.accent).frame(width: 18, height: 18)
                    Image(systemName: "message.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(NeonTheme.accentText)
                }
                Text("Есть ответ от работодателя")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(NeonTheme.text)
                    .lineLimit(1)
                Spacer(minLength: 6)
                Text("Ответить")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(NeonTheme.accentText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(NeonTheme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(NeonTheme.surface2)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(NeonTheme.border, lineWidth: 1))
        } else if let body = metaText {
            HStack {
                Text(body)
                    .font(.system(size: 14))
                    .foregroundColor(NeonTheme.muted)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(NeonTheme.surface2)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(NeonTheme.border, lineWidth: 1))
        }
    }

    private var metaText: String? {
        switch application.status {
        case .viewed: return "Резюме просмотрено"
        case .sent: return "Ждём ответа компании"
        case .rejected: return "К сожалению, не подошли"
        case .invited, .response: return nil
        }
    }

    private var footerRow: some View {
        HStack(spacing: 6) {
            if let location = application.location {
                Text(location.uppercased())
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundColor(NeonTheme.muted)
                    .kerning(0.6)
            }
            if application.location != nil, optionalFormat != nil {
                Text("·").foregroundColor(NeonTheme.muted)
            }
            if let format = optionalFormat {
                Text(format.uppercased())
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundColor(NeonTheme.muted)
                    .kerning(0.6)
            }
            Spacer()
        }
    }

    /// We don't have a workFormat field on Application — return nil today; keeps room for future.
    private var optionalFormat: String? { nil }

    private var relativeAgo: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        formatter.locale = Locale(identifier: "ru_RU")
        return formatter.localizedString(for: application.appliedAt, relativeTo: Date())
    }
}

// MARK: - Status styling (per v-neon-history.jsx)

struct NeonStatusStyle {
    let text: Color
    let tint: Color
    let borderless: Bool

    static func style(for status: ApplicationStatus) -> NeonStatusStyle {
        switch status {
        case .invited, .response:
            return .init(text: NeonTheme.accentText, tint: NeonTheme.accent.opacity(0.85), borderless: true)
        case .viewed:
            return .init(text: NeonTheme.favGold, tint: NeonTheme.favGold.opacity(0.14), borderless: true)
        case .sent:
            return .init(text: NeonTheme.muted, tint: NeonTheme.surface2, borderless: false)
        case .rejected:
            return .init(text: NeonTheme.passRed, tint: NeonTheme.passRed.opacity(0.14), borderless: true)
        }
    }
}

// MARK: - Favorite Row (per B✦ Neon — Избранное)

struct FavoriteRowView: View {
    let favorite: FavoritedJob
    let isApplied: Bool
    let onApply: () -> Void

    private var job: Job { favorite.job }
    private var needsForm: Bool { job.externalApplyUrl != nil }

    var body: some View {
        card
    }

    // MARK: Card

    private var card: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top, spacing: 12) {
                logo
                VStack(alignment: .leading, spacing: 4) {
                    Text(job.title)
                        .font(.system(size: 16.5, weight: .bold))
                        .foregroundColor(NeonTheme.text)
                        .kerning(-0.4)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 7) {
                        Text(job.company)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(NeonTheme.text.opacity(0.78))
                            .lineLimit(1)
                        if !job.location.isEmpty {
                            Text("·").foregroundColor(NeonTheme.mutedDim)
                            HStack(spacing: 3) {
                                Image(systemName: "mappin.and.ellipse")
                                    .font(.system(size: 10, weight: .medium))
                                Text(job.location).lineLimit(1)
                            }
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(NeonTheme.muted)
                        }
                    }
                }
                Spacer(minLength: 0)
            }

            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(job.salary)
                        .font(.system(size: 15.5, weight: .heavy, design: .monospaced))
                        .foregroundColor(NeonTheme.text)
                        .kerning(-0.3)
                        .lineLimit(1)
                    Text(metaLine)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(NeonTheme.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                applyButton
            }

            if needsForm && !isApplied {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11, weight: .bold))
                    Text("Требует заполнения анкеты работодателя")
                        .font(.system(size: 11.5, weight: .semibold))
                    Spacer(minLength: 0)
                }
                .foregroundColor(NeonTheme.favGold)
            }
        }
        .padding(14)
        .background(NeonTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: NeonTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: NeonTheme.cardRadius)
                .stroke(NeonTheme.border, lineWidth: 1)
        )
    }

    @ViewBuilder
    private var applyButton: some View {
        if isApplied {
            HStack(spacing: 6) {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .heavy))
                Text("Отклик отправлен")
                    .font(.system(size: 13.5, weight: .bold))
            }
            .foregroundColor(NeonTheme.accentDark)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(NeonTheme.accent.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        } else if needsForm {
            Button(action: onApply) {
                HStack(spacing: 6) {
                    Image(systemName: "doc.text")
                        .font(.system(size: 12, weight: .bold))
                    Text("Анкета")
                        .font(.system(size: 13.5, weight: .bold))
                }
                .foregroundColor(NeonTheme.text)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(NeonTheme.surface2)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(NeonTheme.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
        } else {
            Button(action: onApply) {
                Text("Откликнуться")
                    .font(.system(size: 13.5, weight: .heavy))
                    .kerning(-0.2)
                    .foregroundColor(NeonTheme.accentText)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(NeonTheme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
        }
    }

    private var logo: some View {
        Group {
            if let urlStr = job.companyLogo, let url = URL(string: urlStr) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let img): img.resizable().aspectRatio(contentMode: .fill)
                    default: logoInitial
                    }
                }
            } else {
                logoInitial
            }
        }
        .frame(width: 46, height: 46)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var logoInitial: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12).fill(NeonTheme.surface2)
            Text(String(job.company.prefix(1)).uppercased())
                .font(.system(size: 16, weight: .heavy))
                .foregroundColor(NeonTheme.text)
        }
    }

    private var metaLine: String {
        var parts: [String] = []
        if let f = job.workFormat, !f.isEmpty { parts.append(f) }
        if let s = job.schedule, !s.isEmpty { parts.append(s) }
        parts.append("добавлено \(relativeAgo)")
        return parts.joined(separator: " · ")
    }

    private var relativeAgo: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        formatter.locale = Locale(identifier: "ru_RU")
        return formatter.localizedString(for: favorite.addedAt, relativeTo: Date())
    }
}

// MARK: - Favorites ViewModel

@MainActor
final class FavoritesViewModel: ObservableObject {
    @Published var favorites: [FavoritedJob] = []
    @Published var pendingUndo: FavoritedJob?
    @Published var undoSecondsLeft = 0

    private let dataPersistence = DataPersistence.shared
    private var observer: NSObjectProtocol?
    private var undoTask: Task<Void, Never>?
    private let undoWindow = 5

    init() {
        observer = NotificationCenter.default.addObserver(
            forName: .swipeHistoryDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.load() }
        }
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    func load() {
        favorites = dataPersistence.getFavoritedJobObjects()
    }

    func remove(jobId: String) {
        guard let removed = favorites.first(where: { $0.id == jobId }) else { return }
        favorites.removeAll { $0.id == jobId }
        dataPersistence.removeFromFavorites(jobId: jobId)
        startUndoCountdown(for: removed)
    }

    func undoRemove() {
        guard let favorite = pendingUndo else { return }
        undoTask?.cancel()
        pendingUndo = nil
        dataPersistence.restoreFavorite(favorite) // notification reloads `favorites`
    }

    private func startUndoCountdown(for favorite: FavoritedJob) {
        undoTask?.cancel()
        pendingUndo = favorite
        undoSecondsLeft = undoWindow
        undoTask = Task { @MainActor [weak self] in
            while let self, self.undoSecondsLeft > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                self.undoSecondsLeft -= 1
            }
            self?.pendingUndo = nil
        }
    }
}

// MARK: - Favorite Undo Toast

private struct FavoriteUndoToast: View {
    let title: String
    let secondsLeft: Int
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "trash")
                .foregroundColor(NeonTheme.bg.opacity(0.7))
            VStack(alignment: .leading, spacing: 2) {
                Text("Убрано из избранного")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(NeonTheme.bg)
                Text(title)
                    .font(.system(size: 12))
                    .foregroundColor(NeonTheme.bg.opacity(0.6))
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Button(action: onUndo) {
                HStack(spacing: 6) {
                    Text("Отменить")
                        .font(.system(size: 13, weight: .heavy))
                    Text("\(secondsLeft)")
                        .font(.system(size: 12, weight: .heavy, design: .monospaced))
                        .frame(minWidth: 16)
                }
                .foregroundColor(NeonTheme.accent)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        // Inverted snackbar: NeonTheme.text is dark in light mode / light in dark mode,
        // so it stays high-contrast against bg in both themes.
        .background(NeonTheme.text)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
    }
}

// MARK: - Activity ViewModel

@MainActor
class ActivityViewModel: ObservableObject {
    @Published var applications: [Application] = []
    @Published var isLoading = false
    @Published var error: Error?
    @Published var canLoadMore = true

    private let apiService = APIService.shared
    private var currentPage = 0
    private let pageSize = 20

    var invitesCount: Int { applications.filter { $0.status == .invited || $0.status == .response }.count }
    var reviewCount: Int { applications.filter { $0.status == .viewed }.count }
    var responsePercent: Int {
        guard !applications.isEmpty else { return 0 }
        let responded = applications.filter { $0.status != .sent }.count
        return Int((Double(responded) / Double(applications.count)) * 100)
    }

    func loadApplications() async {
        isLoading = true
        error = nil
        currentPage = 0

        do {
            let response = try await apiService.loadApplications(page: currentPage, perPage: pageSize)
            self.applications = convertSuperJobApplicationsToApplications(response.items)
            self.canLoadMore = currentPage < (response.pages - 1)
        } catch {
            self.error = error
            print("❌ Error loading applications: \(error)")
        }

        isLoading = false
    }

    func loadMoreApplications() async {
        guard canLoadMore && !isLoading else { return }

        isLoading = true
        currentPage += 1

        do {
            let response = try await apiService.loadApplications(page: currentPage, perPage: pageSize)
            let newApplications = convertSuperJobApplicationsToApplications(response.items)
            self.applications.append(contentsOf: newApplications)
            self.canLoadMore = currentPage < (response.pages - 1)
        } catch {
            self.error = error
            currentPage -= 1
            print("❌ Error loading more applications: \(error)")
        }

        isLoading = false
    }

    private func convertSuperJobApplicationsToApplications(_ applications: [SuperJobApplication]) -> [Application] {
        applications.map { item in
            let vacancy = item.vacancy
            let vacancyId = item.vacancyId.map(String.init) ?? vacancy?.id ?? item.id
            let appliedAt = item.dateSent.map { Date(timeIntervalSince1970: TimeInterval($0)) } ?? Date()
            let hasResponse = item.hasUpdates || item.statusIndicatesResponse

            return Application(
                id: item.id,
                jobTitle: item.positionName ?? vacancy?.profession ?? "Вакансия",
                company: item.firmName ?? vacancy?.firmName ?? "Компания не указана",
                appliedAt: appliedAt,
                status: ApplicationStatus.fromSuperJob(status: item.status, statusText: item.statusText, hasResponse: hasResponse),
                jobId: vacancyId,
                url: vacancy?.link,
                companyLogoUrl: vacancy?.logoUrl,
                salary: vacancy.flatMap { formatSalary($0) },
                location: vacancy?.town?.title,
                hasResponse: hasResponse
            )
        }
    }

    private func formatSalary(_ vacancy: SuperJobVacancy) -> String? {
        let job = JobDataAdapter.shared.convertSuperJobVacancy(vacancy)
        return job.salary == "Зарплата не указана" ? nil : job.salary
    }
}

#Preview {
    ActivityView()
        .environmentObject(OAuthService.shared)
}
