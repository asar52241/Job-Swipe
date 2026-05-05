//
//  ResumeViewModel.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import Foundation
import Combine

@MainActor
class ResumeViewModel: ObservableObject {
    @Published var resumes: [Resume] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var selectedResumeId: String?
    @Published var isAuthenticated: Bool = false
    
    // Notification for resume selection changes
    static let selectedResumeChangedNotification = Notification.Name("SelectedResumeChanged")
    
    private let apiService: APIService
    private let oauthService: OAuthService
    private var cancellables = Set<AnyCancellable>()
    private let resumesPerPage = 20
    
    // User defaults key for storing selected resume ID
    private let selectedResumeKey = "selectedResumeId"
    private let selectedResumeTitleKey = "selectedResumeTitle"
    
    init(apiService: APIService = APIService.shared, oauthService: OAuthService = OAuthService.shared) {
        self.apiService = apiService
        self.oauthService = oauthService
        
        // Load selected resume from storage
        self.selectedResumeId = UserDefaults.standard.string(forKey: selectedResumeKey)
        
        // Observe authentication status
        self.oauthService.$isAuthenticated
            .receive(on: DispatchQueue.main)
            .assign(to: \.isAuthenticated, on: self)
            .store(in: &cancellables)
        
        // Auto-load resumes when authentication becomes available
        self.oauthService.$isAuthenticated
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isAuthenticated in
                guard let self = self else { return }
                
                // Clear error message when authentication status changes
                self.errorMessage = nil
                
                // Auto-load resumes when authentication becomes available
                if isAuthenticated {
                    // Load resumes if we don't have any yet
                    if self.resumes.isEmpty && !self.isLoading {
                        self.loadResumes()
                    }
                } else {
                    // Clear resumes when authentication is lost
                    self.resumes.removeAll()
                    self.selectedResumeId = nil
                    self.saveSelectedResume()
                }
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Public Methods
    
    /// Loads resumes from SuperJob API
    func loadResumes() {
        guard isAuthenticated else {
            errorMessage = "Для просмотра резюме необходимо войти в аккаунт SuperJob"
            return
        }
        
        guard !isLoading else { return }
        
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                let response = try await apiService.loadResumes(
                    page: 0,
                    perPage: resumesPerPage
                )
                
                await MainActor.run {
                    self.resumes = response.items
                    self.isLoading = false
                    
                    // If we have a selected resume ID but no matching resume, clear it
                    if let selectedId = self.selectedResumeId,
                       !self.resumes.contains(where: { $0.id == selectedId }) {
                        self.selectedResumeId = nil
                        self.saveSelectedResume()
                    }
                    
                    print("✅ Loaded \(response.items.count) resumes from SuperJob API")
                }
                
            } catch APIError.authenticationRequired {
                await MainActor.run {
                    self.errorMessage = "Требуется авторизация для загрузки резюме"
                    self.isLoading = false
                }
                
            } catch APIError.authenticationFailed {
                await MainActor.run {
                    self.errorMessage = "Ошибка авторизации. Пожалуйста, войдите заново"
                    self.isLoading = false
                }
                
            } catch APIError.rateLimitExceeded {
                await MainActor.run {
                    self.errorMessage = "Превышен лимит запросов. Попробуйте позже"
                    self.isLoading = false
                }
                
            } catch {
                await MainActor.run {
                    // Enhanced error debugging for decoding issues
                    if let decodingError = error as? DecodingError {
                        print("🔍 Decoding Error Details:")
                        switch decodingError {
                        case .keyNotFound(let key, let context):
                            print("   - Missing key: '\(key.stringValue)'")
                            print("   - Context: \(context.debugDescription)")
                            print("   - Coding path: \(context.codingPath.map { $0.stringValue }.joined(separator: " -> "))")
                        case .typeMismatch(let type, let context):
                            print("   - Type mismatch for: \(type)")
                            print("   - Context: \(context.debugDescription)")
                            print("   - Coding path: \(context.codingPath.map { $0.stringValue }.joined(separator: " -> "))")
                        case .valueNotFound(let type, let context):
                            print("   - Value not found for: \(type)")
                            print("   - Context: \(context.debugDescription)")
                            print("   - Coding path: \(context.codingPath.map { $0.stringValue }.joined(separator: " -> "))")
                        case .dataCorrupted(let context):
                            print("   - Data corrupted")
                            print("   - Context: \(context.debugDescription)")
                            print("   - Coding path: \(context.codingPath.map { $0.stringValue }.joined(separator: " -> "))")
                        @unknown default:
                            print("   - Unknown decoding error: \(decodingError)")
                        }
                        self.errorMessage = "Ошибка формата данных от SuperJob API"
                    } else {
                        self.errorMessage = error.localizedDescription
                        print("❌ Non-decoding error: \(error)")
                    }
                    
                    self.isLoading = false
                    print("❌ Failed to load resumes from API: \(error)")
                }
            }
        }
    }
    
    /// Refreshes the resume list
    func refreshResumes() {
        loadResumes()
    }
    
    /// Selects a resume as the active one for job filtering
    func selectResume(_ resume: Resume) {
        selectedResumeId = resume.id
        saveSelectedResume()
        // Persist title for default query
        if let title = resume.title {
            UserDefaults.standard.set(title, forKey: selectedResumeTitleKey)
        } else {
            UserDefaults.standard.removeObject(forKey: selectedResumeTitleKey)
        }
        // Notify listeners that selected resume changed
        NotificationCenter.default.post(name: ResumeViewModel.selectedResumeChangedNotification, object: resume.id)
        print("✅ Selected resume: \(resume.title ?? "Без названия")")
    }
    
    /// Clears any error messages
    func clearError() {
        errorMessage = nil
    }
    
    /// Gets detailed resume information by ID
    func getResumeDetails(id: String) async -> Resume? {
        guard isAuthenticated else { return resume(withId: id) }
        
        do {
            let resumeDetail = try await apiService.getResumeDetails(id: id)
            return resumeDetail
        } catch {
            print("❌ Failed to fetch resume details: \(error)")
            return resume(withId: id) // Fallback to cached resume
        }
    }
    
    // MARK: - Computed Properties
    
    /// Returns the currently selected resume
    var selectedResume: Resume? {
        guard let selectedId = selectedResumeId else { return nil }
        return resumes.first { $0.id == selectedId }
    }
    
    /// Returns whether there are any resumes available
    var hasResumes: Bool {
        !resumes.isEmpty
    }
    
    /// Returns the total number of resumes
    var resumeCount: Int {
        resumes.count
    }
    
    /// Gets a resume by ID
    func resume(withId id: String) -> Resume? {
        resumes.first { $0.id == id }
    }
    
    /// Checks if a resume is currently selected
    func isSelected(_ resume: Resume) -> Bool {
        selectedResumeId == resume.id
    }
    
    // MARK: - Private Methods
    
    private func saveSelectedResume() {
        if let selectedId = selectedResumeId {
            UserDefaults.standard.set(selectedId, forKey: selectedResumeKey)
        } else {
            UserDefaults.standard.removeObject(forKey: selectedResumeKey)
            UserDefaults.standard.removeObject(forKey: selectedResumeTitleKey)
        }
    }
}
