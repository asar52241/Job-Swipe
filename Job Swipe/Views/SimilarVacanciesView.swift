//
//  SimilarVacanciesView.swift
//  Job Swipe
//
//  A focused listing of vacancies similar to the one a candidate was rejected
//  from. Opened from the rejection chat's "Что дальше" block. Tapping a card
//  opens the in-app vacancy detail screen, where the candidate can apply
//  without leaving the app.
//

import SwiftUI

struct SimilarVacanciesView: View {
    /// Title of the rejected vacancy. Shown as the header subtitle and used as
    /// the source for the keyword cascade.
    let vacancyName: String
    /// SuperJob vacancy ID of the rejected vacancy, used to pull specialization
    /// and location signals for matching.
    let vacancyId: String

    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = SimilarVacanciesViewModel()

    // Apply flow — mirrors SwipeDeckView so candidates can apply in-app
    // instead of being sent to the SuperJob website.
    @State private var selectedJob: Job?
    @State private var submittedJobIds: Set<String> = []
    @State private var externalApplyPrompt: ExternalApplyPrompt?
    @State private var externalSafariUrl: IdentifiedURL?
    @State private var applyToastMessage: String?
    @State private var isApplyToastError: Bool = false

    var body: some View {
        ZStack {
            NeonTheme.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                content
            }
        }
        .preferredColorScheme(.dark)
        .task { await viewModel.load(vacancyName: vacancyName, vacancyId: vacancyId) }
        .overlay(alignment: .top) {
            if let applyToastMessage {
                ApplyToastView(text: applyToastMessage, isError: isApplyToastError)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(2000)
            }
        }
        .sheet(item: $externalApplyPrompt) { prompt in
            ExternalApplySheet(
                prompt: prompt,
                onOpen: {
                    externalSafariUrl = IdentifiedURL(url: prompt.url)
                    externalApplyPrompt = nil
                },
                onCancel: {
                    externalApplyPrompt = nil
                }
            )
            .presentationDetents([.medium])
        }
        .fullScreenCover(item: $externalSafariUrl) { item in
            SafariView(url: item.url).ignoresSafeArea()
        }
        .fullScreenCover(item: $selectedJob) { job in
            VacancyDetailFullScreen(
                job: job,
                isFavorited: DataPersistence.shared.isJobFavorited(job.id),
                onDislike: { selectedJob = nil },
                onLike: {
                    selectedJob = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        submitApplication(for: job)
                    }
                },
                onFavorite: {
                    DataPersistence.shared.saveSwipe(
                        jobId: job.id,
                        action: .favorite,
                        jobTitle: job.title,
                        jobCompany: job.company
                    )
                    DataPersistence.shared.syncFavoritedJobObject(job, isFavorited: DataPersistence.shared.isJobFavorited(job.id))
                },
                onDismiss: { selectedJob = nil }
            )
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(NeonTheme.text)
                    .frame(width: 36, height: 36)
                    .background(NeonTheme.surface2)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(NeonTheme.border, lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("Похожие вакансии")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(NeonTheme.text)
                    .kerning(-0.4)
                Text(vacancyName)
                    .font(.system(size: 12))
                    .foregroundColor(NeonTheme.muted)
                    .lineLimit(1)
            }

            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(NeonTheme.surface)
        .overlay(
            Rectangle().fill(NeonTheme.border).frame(height: 1),
            alignment: .bottom
        )
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading && viewModel.jobs.isEmpty {
            ProgressView()
                .tint(NeonTheme.accent)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = viewModel.errorMessage, viewModel.jobs.isEmpty {
            emptyState(text: error)
        } else if viewModel.jobs.isEmpty {
            emptyState(text: "Похожих вакансий пока не нашлось")
        } else {
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(viewModel.jobs) { job in
                        SimilarVacancyCard(job: job)
                            .onTapGesture { selectedJob = job }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func emptyState(text: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "rectangle.stack.badge.xmark")
                .font(.system(size: 34, weight: .light))
                .foregroundColor(NeonTheme.muted)
            Text(text)
                .font(.system(size: 14))
                .foregroundColor(NeonTheme.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Apply flow

    /// Submits an in-app application, mirroring SwipeDeckView.submitApplication.
    /// Falls back to the employer's external form only when SuperJob refuses the
    /// standard /send_cv_on_vacancy/ request (questionnaire-gated vacancies).
    private func submitApplication(for job: Job) {
        guard !submittedJobIds.contains(job.id) else { return }
        submittedJobIds.insert(job.id)

        // Vacancy already has a known external form — skip the API entirely.
        if job.externalApplyUrl != nil {
            if let prompt = ExternalApplyPrompt(job: job, candidateUrl: nil) {
                externalApplyPrompt = prompt
            } else {
                submittedJobIds.remove(job.id)
                showApplyToast("Эта вакансия требует анкеты на сайте работодателя", isError: true)
            }
            return
        }

        Task {
            do {
                _ = try await APIService.shared.applyToJob(vacancyId: job.id, message: nil)
                await MainActor.run { showApplyToast("Отклик отправлен", isError: false) }
            } catch APIError.requiresExternalApplication(let url) {
                await MainActor.run {
                    if let prompt = ExternalApplyPrompt(job: job, candidateUrl: url) {
                        externalApplyPrompt = prompt
                    } else {
                        submittedJobIds.remove(job.id)
                        showApplyToast("Эта вакансия требует анкеты на сайте работодателя", isError: true)
                    }
                }
            } catch {
                await MainActor.run {
                    submittedJobIds.remove(job.id)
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
}

// MARK: - Card

struct SimilarVacancyCard: View {
    let job: Job

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                logo
                VStack(alignment: .leading, spacing: 2) {
                    Text(job.company)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(NeonTheme.text)
                        .kerning(-0.3)
                        .lineLimit(1)
                    if !job.location.isEmpty {
                        Text(job.location.uppercased())
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(NeonTheme.muted)
                            .kerning(0.4)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(NeonTheme.muted)
            }

            Text(job.title)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(NeonTheme.text)
                .kerning(-0.4)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Text(job.salary)
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .foregroundColor(NeonTheme.accent)
                .kerning(-0.3)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NeonTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(NeonTheme.border, lineWidth: 1))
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
        .frame(width: 34, height: 34)
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private var logoInitial: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9).fill(NeonTheme.surface2)
            Text(String(job.company.prefix(1)).uppercased())
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(NeonTheme.text)
        }
    }
}

// MARK: - ViewModel

@MainActor
final class SimilarVacanciesViewModel: ObservableObject {
    @Published var jobs: [Job] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    /// Stop broadening once a tier has produced at least this many results.
    private let targetCount = 10
    private let perTierCount = 20

    func load(vacancyName: String, vacancyId: String) async {
        guard jobs.isEmpty, !isLoading else { return }
        isLoading = true
        errorMessage = nil
        do {
            jobs = try await fetchSimilar(vacancyName: vacancyName, vacancyId: vacancyId)
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    /// Runs the narrow→broad cascade, excludes already-seen vacancies, and
    /// ranks the survivors by relevance to the rejected role.
    private func fetchSimilar(vacancyName: String, vacancyId: String) async throws -> [Job] {
        // Pull the source vacancy for the strongest signals (specialization,
        // town, salary). Best-effort: an archived/expired vacancy just degrades
        // the cascade to the title-only tiers.
        let source = try? await APIService.shared.getJobDetails(id: vacancyId)
        let specializationIds = source?.specializationIds ?? []
        let townId = source?.town?.id.isEmpty == false ? source?.town?.id : nil
        let coreKeyword = Self.coreKeyword(from: vacancyName, employer: source?.firmName)

        let tiers = Self.tiers(specializationIds: specializationIds, coreKeyword: coreKeyword, townId: townId)
        let excludedIds = Self.excludedIds(sourceId: vacancyId)

        var collected: [SuperJobVacancy] = []
        var seen = Set<String>()
        for tier in tiers {
            let response = try await APIService.shared.searchVacancies(
                page: 0,
                perPage: perTierCount,
                keyword: tier.keyword,
                townId: tier.townId,
                catalogues: tier.catalogues
            )
            for vacancy in response.items where !excludedIds.contains(vacancy.id) && seen.insert(vacancy.id).inserted {
                collected.append(vacancy)
            }
            if collected.count >= targetCount { break }
        }

        let ranked = Self.ranked(collected, source: source, coreKeyword: coreKeyword)
        return ranked.map(JobDataAdapter.shared.convertSuperJobVacancy)
    }

    // MARK: - Cascade construction

    private struct Tier {
        let catalogues: [String]
        let keyword: String?
        let townId: String?
    }

    private static func tiers(specializationIds: [String], coreKeyword: String, townId: String?) -> [Tier] {
        // The role word (first token of the cleaned title, e.g. "менеджер") is
        // the most reliable similarity signal. SuperJob catalogues are demoted
        // below it because some are cross-cutting tags ("Без опыта, студенты")
        // rather than professions, so filtering by them alone returns noise.
        let head = coreKeyword.split(separator: " ").first.map(String.init)
        let hasCatalogues = !specializationIds.isEmpty

        var tiers: [Tier] = []
        // Specialization ∩ role ∩ city — narrowest and most precise.
        if hasCatalogues, let head {
            tiers.append(Tier(catalogues: specializationIds, keyword: head, townId: townId))
        }
        // Full cleaned title in the same city.
        if !coreKeyword.isEmpty {
            tiers.append(Tier(catalogues: [], keyword: coreKeyword, townId: townId))
        }
        // Role word in the same city — the workhorse for same-role matches.
        if let head, head != coreKeyword {
            tiers.append(Tier(catalogues: [], keyword: head, townId: townId))
        }
        // Specialization in the same city — broad fallback below the role tiers.
        if hasCatalogues {
            tiers.append(Tier(catalogues: specializationIds, keyword: nil, townId: townId))
        }
        // Role word anywhere — last resort to avoid an empty screen.
        if let head {
            tiers.append(Tier(catalogues: [], keyword: head, townId: nil))
        }
        return tiers
    }

    // MARK: - Keyword normalization

    private static let stopwords: Set<String> = [
        "в", "во", "на", "и", "с", "со", "по", "для", "от", "до", "к", "о", "об",
        "за", "из", "у", "the", "of", "a", "and", "in", "on"
    ]

    /// Reduces a vacancy title to its searchable core: drops parenthetical
    /// noise, prepositions/conjunctions, and the employer's own name so the
    /// SuperJob keyword search isn't forced to match the whole branded phrase.
    static func coreKeyword(from title: String, employer: String?) -> String {
        let withoutParens = title.replacingOccurrences(
            of: "\\([^)]*\\)", with: " ", options: .regularExpression
        )
        let employerTokens = Set(tokens(of: employer ?? ""))
        return tokens(of: withoutParens)
            .filter { $0.count > 1 && !stopwords.contains($0) && !employerTokens.contains($0) }
            .joined(separator: " ")
    }

    private static func tokens(of text: String) -> [String] {
        text.lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
    }

    // MARK: - Exclusion

    private static func excludedIds(sourceId: String) -> Set<String> {
        var ids = Set(DataPersistence.shared.getSwipeHistory().map { $0.jobId })
        ids.insert(sourceId)
        return ids
    }

    // MARK: - Relevance ranking

    private static func ranked(_ vacancies: [SuperJobVacancy], source: SuperJobVacancy?, coreKeyword: String) -> [SuperJobVacancy] {
        let sourceSpecs = Set(source?.specializationIds ?? [])
        let sourceTownId = source?.town?.id
        let sourceSalary = midSalary(source)
        let coreTokens = Set(coreKeyword.split(separator: " ").map(String.init))

        return vacancies
            .map { (vacancy: $0, score: score($0, sourceSpecs: sourceSpecs, sourceTownId: sourceTownId, sourceSalary: sourceSalary, coreTokens: coreTokens)) }
            .sorted { $0.score > $1.score }
            .map { $0.vacancy }
    }

    private static func score(_ vacancy: SuperJobVacancy, sourceSpecs: Set<String>, sourceTownId: String?, sourceSalary: Int?, coreTokens: Set<String>) -> Double {
        var score = 0.0
        // Same specialization (only present when the list response carries it).
        if !sourceSpecs.isEmpty && !Set(vacancy.specializationIds).isDisjoint(with: sourceSpecs) {
            score += 3
        }
        // Same city.
        if let sourceTownId, !sourceTownId.isEmpty, vacancy.town?.id == sourceTownId {
            score += 2
        }
        // Salary proximity.
        if let sourceSalary, sourceSalary > 0, let salary = midSalary(vacancy), salary > 0 {
            let ratio = Double(abs(salary - sourceSalary)) / Double(sourceSalary)
            if ratio <= 0.25 { score += 2 } else if ratio <= 0.5 { score += 1 }
        }
        // Title token overlap.
        if !coreTokens.isEmpty {
            let titleTokens = Set(tokens(of: vacancy.profession))
            score += Double(titleTokens.intersection(coreTokens).count)
        }
        return score
    }

    private static func midSalary(_ vacancy: SuperJobVacancy?) -> Int? {
        guard let vacancy else { return nil }
        let bounds = [vacancy.paymentFrom ?? 0, vacancy.paymentTo ?? 0].filter { $0 > 0 }
        if !bounds.isEmpty { return bounds.reduce(0, +) / bounds.count }
        return (vacancy.payment ?? 0) > 0 ? vacancy.payment : nil
    }
}

#Preview {
    SimilarVacanciesView(vacancyName: "iOS разработчик", vacancyId: "123")
}
