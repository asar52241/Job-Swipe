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
    
    private let apiService: APIService
    private let oauthService: OAuthService
    private let dataAdapter = JobDataAdapter.shared
    private var cancellables = Set<AnyCancellable>()
    private let jobsPerPage = 20
    private var hasAttemptedInitialLoad = false // 🐞 Track if we've tried loading once
    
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
        hasAttemptedInitialLoad = true // 🐞 Mark that we've attempted loading
        
        guard isAuthenticated else {
            errorMessage = "Для просмотра вакансий необходимо войти в аккаунт HeadHunter"
            return
        }
        
        loadJobsFromAPI(page: 0, isLoadMore: false)
    }
    
    /// Loads jobs from HH.ru API
    func loadJobs() {
        hasAttemptedInitialLoad = true // 🐞 Mark that we've attempted loading
        
        guard isAuthenticated else {
            errorMessage = "Для просмотра вакансий необходимо войти в аккаунт HeadHunter"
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
            errorMessage = "Для поиска вакансий необходимо войти в аккаунт HeadHunter"
            return
        }
        
        loadJobsFromAPI(page: 0, isLoadMore: false)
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
    
    private func loadJobsFromAPI(page: Int, isLoadMore: Bool) {
        guard !isLoading else { return }
        
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                let searchQuery = searchText.isEmpty ? nil : searchText
                // If user has selected resume, prefer resume-based recommendations
                if let resumeId = UserDefaults.standard.string(forKey: "selectedResumeId"), !resumeId.isEmpty {
                    let response = try await apiService.loadJobsForResume(
                        resumeId: resumeId,
                        page: page,
                        perPage: jobsPerPage
                    )
                    let convertedJobs = dataAdapter.convertJobSearchResponse(response)
                    
                    await MainActor.run {
                        if isLoadMore {
                            self.jobs.append(contentsOf: convertedJobs)
                        } else {
                            self.jobs = convertedJobs
                        }
                        self.currentPage = page
                        self.hasMoreJobs = response.page < response.pages - 1
                        self.isLoading = false
                        print("✅ Loaded \(convertedJobs.count) resume-based jobs (page \(page))")
                    }
                } else {
                    let response = try await apiService.loadJobs(
                        page: page,
                        perPage: jobsPerPage,
                        searchText: searchQuery
                    )
                    let convertedJobs = dataAdapter.convertJobSearchResponse(response)
                    
                    await MainActor.run {
                        if isLoadMore {
                            self.jobs.append(contentsOf: convertedJobs)
                        } else {
                            self.jobs = convertedJobs
                        }
                        self.currentPage = page
                        self.hasMoreJobs = response.page < response.pages - 1
                        self.isLoading = false
                        print("✅ Loaded \(convertedJobs.count) jobs from HH.ru API (page \(page))")
                    }
                }
                
            } catch APIError.authenticationRequired {
                await MainActor.run {
                    self.errorMessage = "Требуется авторизация для загрузки вакансий"
                    self.isLoading = false
                }
                
            } catch APIError.authenticationFailed {
                await MainActor.run {
                    self.errorMessage = "Ошибка авторизации. Пожалуйста, войдите заново"
                    self.isLoading = false
                    self.logout()
                }
                
            } catch APIError.rateLimitExceeded {
                await MainActor.run {
                    self.errorMessage = "Превышен лимит запросов. Попробуйте позже"
                    self.isLoading = false
                }
                
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.isLoading = false
                    print("❌ Failed to load jobs from API: \(error)")
                }
            }
        }
    }
    

} 