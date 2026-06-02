//
//  JobViewModel.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import Foundation
import Combine

@MainActor
class JobViewModel: ObservableObject {
    @Published var jobs: [Job] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var isAuthenticated: Bool = false
    @Published var currentPage: Int = 0
    @Published var hasMoreJobs: Bool = true
    @Published var searchText: String = ""
    @Published var activeFilters: SearchFilters = SearchFilters()
    @Published private(set) var currentLevel: CascadeLevel = .personalized

    private let apiService: APIService
    private let oauthService: OAuthService
    private let dataAdapter = JobDataAdapter.shared
    private var cancellables = Set<AnyCancellable>()
    private let jobsPerPage = 20
    private var hasAttemptedInitialLoad = false // 🐞 Track if we've tried loading once
    private var loadTask: Task<Void, Never>?
    private var loadGeneration: Int = 0

    /// Cascade levels for the "infinite" feed. When the current level is exhausted,
    /// the view model falls through to the next applicable level instead of going empty.
    enum CascadeLevel: Int, CaseIterable {
        case personalized = 0   // id_resume + town  (SuperJob recommendations)
        case keywordTown = 1    // keyword (resume title) + town
        case keyword = 2        // keyword only, country-wide
        case townOnly = 3       // town only, no keyword

        var description: String {
            switch self {
            case .personalized: return "персональная подборка"
            case .keywordTown:  return "смежные в городе"
            case .keyword:      return "смежные везде"
            case .townOnly:     return "все в городе"
            }
        }

        func isApplicable(resumeId: String?, keyword: String?) -> Bool {
            switch self {
            case .personalized: return resumeId?.isEmpty == false
            case .keywordTown, .keyword: return keyword?.isEmpty == false
            case .townOnly: return true
            }
        }

        func params(resumeId: String?, keyword: String?) -> (resumeId: String?, keyword: String?, townId: String?) {
            switch self {
            case .personalized:
                return (resumeId, nil, SuperJobConfig.defaultTownId)
            case .keywordTown:
                return (nil, keyword, SuperJobConfig.defaultTownId)
            case .keyword:
                return (nil, keyword, nil)
            case .townOnly:
                return (nil, nil, SuperJobConfig.defaultTownId)
            }
        }

        func nextApplicable(resumeId: String?, keyword: String?) -> CascadeLevel? {
            var raw = self.rawValue + 1
            while let candidate = CascadeLevel(rawValue: raw) {
                if candidate.isApplicable(resumeId: resumeId, keyword: keyword) {
                    return candidate
                }
                raw += 1
            }
            return nil
        }

        static func firstApplicable(resumeId: String?, keyword: String?) -> CascadeLevel {
            CascadeLevel.allCases.first {
                $0.isApplicable(resumeId: resumeId, keyword: keyword)
            } ?? .townOnly
        }
    }
    
    init(apiService: APIService = APIService.shared, oauthService: OAuthService = OAuthService.shared) {
        self.apiService = apiService
        self.oauthService = oauthService
        
        // Observe authentication status
        self.oauthService.$isAuthenticated
            .receive(on: DispatchQueue.main)
            .assign(to: \.isAuthenticated, on: self)
            .store(in: &cancellables)
        
        // 🐞 Bug fix: React to authentication changes and load jobs automatically
        self.oauthService.$isAuthenticated
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isAuthenticated in
                guard let self = self else { return }
                
                // Clear error message when authentication status changes
                self.errorMessage = nil
                
                // Auto-load jobs when authentication becomes available
                if isAuthenticated {
                    // Reset the attempt flag to allow loading when auth becomes available
                    self.hasAttemptedInitialLoad = false
                    // Load jobs if we don't have any yet
                    if !self.hasJobs && !self.isLoading {
                        self.loadInitialJobs()
                    }
                }
            }
            .store(in: &cancellables)
        
        // Listen for resume selection changes to refetch jobs with proper filter
        NotificationCenter.default.addObserver(forName: ResumeViewModel.selectedResumeChangedNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self = self else { return }
            Task { @MainActor in
                if self.isAuthenticated {
                    self.loadInitialJobs()
                }
            }
        }
        
        // 🐞 Bug fix: Don't call loadInitialJobs() immediately in init
        // Let the authentication status observer handle it instead
    }
    
    // MARK: - Public Methods
    
    /// Loads initial jobs from API (requires authentication)
    func loadInitialJobs() {
        currentPage = 0
        hasMoreJobs = true
        jobs.removeAll()
        currentLevel = CascadeLevel.firstApplicable(
            resumeId: storedResumeId(),
            keyword: storedKeyword()
        )
        hasAttemptedInitialLoad = true // 🐞 Mark that we've attempted loading

        guard isAuthenticated else {
            errorMessage = "Для просмотра вакансий необходимо войти в аккаунт SuperJob"
            return
        }

        loadJobsFromAPI(page: 0, isLoadMore: false)
    }
    
    /// Loads jobs from SuperJob API
    func loadJobs() {
        hasAttemptedInitialLoad = true // 🐞 Mark that we've attempted loading
        
        guard isAuthenticated else {
            errorMessage = "Для просмотра вакансий необходимо войти в аккаунт SuperJob"
            return
        }
        
        loadJobsFromAPI(page: 0, isLoadMore: false)
    }
    
    /// Loads more jobs for pagination
    func loadMoreJobs() {
        guard isAuthenticated && hasMoreJobs && !isLoading else { return }
        loadJobsFromAPI(page: currentPage + 1, isLoadMore: true)
    }
    
    /// Searches jobs with specific text
    func searchJobs(text: String) {
        searchText = text
        currentPage = 0
        hasMoreJobs = true
        jobs.removeAll()
        
        guard isAuthenticated else {
            errorMessage = "Для поиска вакансий необходимо войти в аккаунт SuperJob"
            return
        }
        
        loadJobsFromAPI(page: 0, isLoadMore: false)
    }
    
    /// Applies new search filters and reloads from scratch
    func applyFilters(_ filters: SearchFilters) {
        activeFilters = filters
        loadInitialJobs()
    }

    /// Refreshes the job list
    func refreshJobs() {
        loadInitialJobs()
    }
    
    /// Gets detailed job information by ID
    func getJobDetails(id: String) async -> Job? {
        guard isAuthenticated else { return job(withId: id) }
        
        do {
            let jobDetail = try await apiService.getJobDetails(id: id)
            return dataAdapter.convertJobDetail(jobDetail)
        } catch {
            print("❌ Failed to fetch job details: \(error)")
            return job(withId: id) // Fallback to cached job
        }
    }
    
    /// Starts OAuth authentication flow
    func startAuthentication() {
        oauthService.startAuthorizationFlow()
    }
    
    /// Logs out the user
    func logout() {
        oauthService.logout()
        jobs.removeAll() // Clear jobs after logout
        errorMessage = nil
    }
    
    /// Clears any error messages
    func clearError() {
        errorMessage = nil
    }
    
    /// Ensures jobs are loaded if authenticated and no jobs exist
    func ensureJobsLoaded() {
        if isAuthenticated && !hasJobs && !isLoading {
            loadJobs()
        }
    }
    
    // MARK: - Computed Properties
    
    /// Returns the total number of jobs
    var jobCount: Int {
        jobs.count
    }
    
    /// Returns whether there are any jobs available
    var hasJobs: Bool {
        !jobs.isEmpty
    }

    /// Number of currently-loaded vacancies posted within the last 24 hours
    /// that the user has not yet swiped past. Drives the "NEW today" header badge.
    var newTodayCount: Int {
        let cutoff = Date().addingTimeInterval(-24 * 60 * 60)
        let dismissedIds = DataPersistence.shared.getDismissedJobIds()
        return jobs.reduce(0) { count, job in
            guard !dismissedIds.contains(job.id),
                  let dateString = job.postedDate,
                  let date = JobViewModel.iso8601Parser.date(from: dateString),
                  date >= cutoff
            else { return count }
            return count + 1
        }
    }

    private static let iso8601Parser: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
    
    /// Gets a job by ID
    func job(withId id: String) -> Job? {
        jobs.first { $0.id == id }
    }
    
    /// Gets a job at a specific index
    func job(at index: Int) -> Job? {
        guard index >= 0 && index < jobs.count else { return nil }
        return jobs[index]
    }
    
    // MARK: - Private Methods

    private func storedResumeId() -> String? {
        let value = UserDefaults.standard.string(forKey: "selectedResumeId") ?? ""
        return value.isEmpty ? nil : value
    }

    private func storedKeyword() -> String? {
        if !searchText.isEmpty { return searchText }
        let title = UserDefaults.standard.string(forKey: "selectedResumeTitle") ?? ""
        return title.isEmpty ? nil : title
    }

    private func loadJobsFromAPI(page: Int, isLoadMore: Bool) {
        // Cancel any in-flight request — prevents stale responses overwriting filtered results
        loadTask?.cancel()
        loadGeneration += 1
        let generation = loadGeneration

        isLoading = true
        errorMessage = nil

        // Don't use id_resume (personalized recommendations mode) when filters are active —
        // SuperJob API in recommendations mode ignores type_of_work, payment_from, etc.
        let resumeId = activeFilters.isActive ? nil : storedResumeId()

        // Use filter keyword for cascade level selection when set
        let cascadeKeyword = activeFilters.keyword.isEmpty ? storedKeyword() : activeFilters.keyword
        let level = isLoadMore ? currentLevel : CascadeLevel.firstApplicable(resumeId: resumeId, keyword: cascadeKeyword)
        let params = level.params(resumeId: resumeId, keyword: cascadeKeyword)

        // Snapshot filters at Task creation — captures intent at call time
        let filtersSnapshot = activeFilters

        loadTask = Task {
            do {
                let response = try await apiService.searchVacancies(
                    page: page,
                    perPage: jobsPerPage,
                    resumeId: params.resumeId,
                    keyword: params.keyword,
                    townId: params.townId,
                    filters: filtersSnapshot
                )
                let convertedJobs = dataAdapter.convertJobSearchResponse(response)

                await MainActor.run {
                    // Discard results from superseded requests
                    guard self.loadGeneration == generation else { return }

                    if isLoadMore {
                        self.jobs.append(contentsOf: convertedJobs)
                    } else {
                        self.jobs = convertedJobs
                    }
                    self.currentPage = page
                    self.currentLevel = level
                    self.isLoading = false

                    let isLastPageOfLevel = response.page >= response.pages - 1
                    if isLastPageOfLevel {
                        if let next = level.nextApplicable(resumeId: resumeId, keyword: cascadeKeyword) {
                            self.currentLevel = next
                            self.currentPage = -1
                            self.hasMoreJobs = true
                            print("⤵️ Cascade: \(level.description) исчерпан, переходим на «\(next.description)»")
                        } else {
                            self.hasMoreJobs = false
                            print("✅ Cascade: все уровни исчерпаны")
                        }
                    } else {
                        self.hasMoreJobs = true
                    }

                    print("✅ Loaded \(convertedJobs.count) jobs · уровень «\(level.description)» · page \(page)")
                }

            } catch is CancellationError {
                // Cancelled by a newer request — don't touch state
                return

            } catch APIError.authenticationRequired {
                await MainActor.run {
                    guard self.loadGeneration == generation else { return }
                    self.errorMessage = "Требуется авторизация для загрузки вакансий"
                    self.isLoading = false
                }

            } catch APIError.authenticationFailed {
                await MainActor.run {
                    guard self.loadGeneration == generation else { return }
                    self.errorMessage = "Ошибка авторизации. Пожалуйста, войдите заново"
                    self.isLoading = false
                    self.logout()
                }

            } catch APIError.rateLimitExceeded {
                await MainActor.run {
                    guard self.loadGeneration == generation else { return }
                    self.errorMessage = "Превышен лимит запросов. Попробуйте позже"
                    self.isLoading = false
                }

            } catch {
                await MainActor.run {
                    guard self.loadGeneration == generation else { return }
                    self.errorMessage = error.localizedDescription
                    self.isLoading = false
                    print("❌ Failed to load jobs from API: \(error)")
                }
            }
        }
    }

}
