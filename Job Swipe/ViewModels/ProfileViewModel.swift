//
//  ProfileViewModel.swift
//  Job Swipe
//

import Foundation
import Combine

@MainActor
final class ProfileViewModel: ObservableObject {
    @Published var userProfile: UserProfile?
    @Published var applications: [SuperJobApplication] = []
    @Published var isLoadingProfile: Bool = false
    @Published var isLoadingApplications: Bool = false

    private let apiService: APIService
    private let oauthService: OAuthService
    private var cancellables = Set<AnyCancellable>()

    init(apiService: APIService = .shared, oauthService: OAuthService = .shared) {
        self.apiService = apiService
        self.oauthService = oauthService

        oauthService.$isAuthenticated
            .receive(on: DispatchQueue.main)
            .sink { [weak self] auth in
                guard let self else { return }
                if auth {
                    self.refresh()
                } else {
                    self.userProfile = nil
                    self.applications = []
                }
            }
            .store(in: &cancellables)
    }

    func refresh() {
        guard oauthService.isAuthenticated else { return }
        Task { await loadProfile() }
        Task { await loadApplications() }
    }

    private func loadProfile() async {
        guard !isLoadingProfile else { return }
        isLoadingProfile = true
        defer { isLoadingProfile = false }
        do {
            self.userProfile = try await apiService.getUserProfile()
        } catch {
            print("⚠️ Failed to load user profile: \(error)")
        }
    }

    private func loadApplications() async {
        guard !isLoadingApplications else { return }
        isLoadingApplications = true
        defer { isLoadingApplications = false }
        do {
            let response = try await apiService.loadApplications(page: 0, perPage: 100)
            self.applications = response.items
        } catch {
            print("⚠️ Failed to load applications: \(error)")
        }
    }

    // MARK: - Display values

    var displayName: String {
        guard let profile = userProfile else {
            return oauthService.isAuthenticated ? "Загрузка…" : "Гость"
        }
        let first = profile.firstName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let last = profile.lastName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !first.isEmpty, let initial = last.first {
            return "\(first) \(initial)."
        }
        if !first.isEmpty { return first }
        if !last.isEmpty { return last }
        return profile.email ?? "—"
    }

    var initials: String {
        guard let profile = userProfile else { return "—" }
        let first = profile.firstName?.trimmingCharacters(in: .whitespacesAndNewlines).first.map(String.init) ?? ""
        let last = profile.lastName?.trimmingCharacters(in: .whitespacesAndNewlines).first.map(String.init) ?? ""
        let combined = (first + last).uppercased()
        if !combined.isEmpty { return combined }
        if let emailFirst = profile.email?.first.map(String.init) {
            return emailFirst.uppercased()
        }
        return "?"
    }

    var totalApplications: Int { applications.count }

    var viewedCount: Int {
        applications.filter { ($0.statusText ?? "").lowercased().contains("просмотр") }.count
    }

    var invitationCount: Int {
        applications.filter {
            let s = ($0.statusText ?? "").lowercased()
            return s.contains("приглаш") || s.contains("invit")
        }.count
    }
}
