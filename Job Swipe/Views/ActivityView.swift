import SwiftUI

struct ActivityView: View {
    @EnvironmentObject private var oauthService: OAuthService
    @StateObject private var viewModel = ActivityViewModel()
    
    var body: some View {
        NavigationView {
            ZStack {
                // Background color
                Color(red: 246/255, green: 246/255, blue: 246/255)
                    .ignoresSafeArea()
                
                content
            }
        }
        .navigationTitle("Активность")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await viewModel.loadApplications()
        }
        .task {
            await viewModel.loadApplications()
        }
    }
    
    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading && viewModel.applications.isEmpty {
            loadingView
        } else if viewModel.applications.isEmpty && !viewModel.isLoading {
            emptyStateView
        } else if let error = viewModel.error {
            errorView(error)
        } else {
            applicationsList
        }
    }
    
    private var loadingView: some View {
        VStack(spacing: 20) {
            ProgressView()
                .scaleEffect(1.5)
                .tint(.blue)
            
            Text("Загружаем ваши отклики...")
                .font(.body)
                .foregroundColor(.secondary)
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            // Header
            VStack(spacing: 12) {
                Image(systemName: "tray.full")
                    .font(.system(size: 50))
                    .foregroundColor(.blue)
                
                Text("Активность откликов")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
            }
            .padding(.top, 40)
            
            // Empty state content
            VStack(spacing: 16) {
                Text("Вы пока не откликались на вакансии")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                Text("Начните откликаться на интересные вакансии в разделе \"Поиск\", чтобы отслеживать статус ваших заявок")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                Button("Обновить") {
                    Task {
                        await viewModel.loadApplications()
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
            }
            .padding(.vertical, 20)
            .background(Color(.systemBackground).opacity(0.7))
            .cornerRadius(16)
            .padding(.horizontal)
            
            Spacer()
        }
    }
    
    private func errorView(_ error: Error) -> some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 50))
                .foregroundColor(.orange)
            
            Text("Ошибка загрузки")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text(error.localizedDescription)
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button("Повторить") {
                Task {
                    await viewModel.loadApplications()
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }
    
    private var applicationsList: some View {
        List {
            ForEach(viewModel.applications) { application in
                ApplicationRowView(application: application)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .padding(.vertical, 4)
            }
            
            if viewModel.canLoadMore && !viewModel.isLoading {
                HStack {
                    Spacer()
                    ProgressView()
                        .onAppear {
                            Task {
                                await viewModel.loadMoreApplications()
                            }
                        }
                    Spacer()
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .background(Color.clear)
    }
}

// MARK: - Application Row View
struct ApplicationRowView: View {
    let application: Application
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header with company and status
            HStack {
                // Company logo or placeholder
                AsyncImage(url: URL(string: application.companyLogoUrl ?? "")) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } placeholder: {
                    Image(systemName: "building.2")
                        .foregroundColor(.gray)
                }
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(application.company)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    Text(application.jobTitle)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .lineLimit(2)
                }
                
                Spacer()
                
                // Status badge
                StatusBadge(status: application.status)
            }
            
            // Additional info
            HStack {
                if let salary = application.salary {
                    Label(salary, systemImage: "rublesign.circle")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                if let location = application.location {
                    Label(location, systemImage: "location")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Text(application.appliedAt, style: .date)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            // Response indicator
            if application.hasResponse {
                HStack {
                    Image(systemName: "envelope.badge")
                        .foregroundColor(.orange)
                    Text("Есть ответ от работодателя")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.orange)
                    Spacer()
                }
            }
        }
        .padding()
        .background(Color(.systemBackground).opacity(0.8))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
        .onTapGesture {
            if let url = URL(string: application.url ?? "") {
                UIApplication.shared.open(url)
            }
        }
    }
}

// MARK: - Status Badge
struct StatusBadge: View {
    let status: ApplicationStatus
    
    var body: some View {
        Text(status.displayName)
            .font(.caption)
            .fontWeight(.medium)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(statusColor.opacity(0.2))
            .foregroundColor(statusColor)
            .cornerRadius(8)
    }
    
    private var statusColor: Color {
        switch status.color {
        case "blue": return .blue
        case "orange": return .orange
        case "green": return .green
        case "red": return .red
        case "purple": return .purple
        default: return .gray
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
            currentPage -= 1 // Revert page increment on error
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
                companyLogoUrl: vacancy?.clientLogo,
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
