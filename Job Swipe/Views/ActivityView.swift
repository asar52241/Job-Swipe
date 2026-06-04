import SwiftUI

struct ActivityView: View {
    @EnvironmentObject private var oauthService: OAuthService
    @StateObject private var viewModel = ActivityViewModel()
    @State private var filter: ActivityFilter = .all

    var body: some View {
        ZStack {
            NeonTheme.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                neonHeader
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 16)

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
        }
        .toolbar(.hidden, for: .navigationBar)
        .refreshable { await viewModel.loadApplications() }
        .task { await viewModel.loadApplications() }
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
