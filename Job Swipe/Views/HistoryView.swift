//
//  HistoryView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import SwiftUI

// MARK: - Filter Type Enum

enum HistoryFilter: CaseIterable {
    case all
    case liked
    case disliked
    case favorited
    
    var title: String {
        switch self {
        case .all:
            return "Все"
        case .liked:
            return "Понравились"
        case .disliked:
            return "Не подошли"
        case .favorited:
            return "Избранные"
        }
    }
}

// MARK: - Notification Extension

extension Notification.Name {
    static let swipeHistoryDidChange = Notification.Name("swipeHistoryDidChange")
}

// MARK: - History View Model

class HistoryViewModel: ObservableObject {
    @Published var likedCount: Int = 0
    @Published var dislikedCount: Int = 0
    @Published var favoritedCount: Int = 0
    @Published var swipeHistory: [SwipeRecord] = []
    @Published var currentFilter: HistoryFilter = .all
    @Published var pendingUndoJob: SwipeRecord?
    @Published var showUndoSnackbar: Bool = false
    @Published var undoProgress: Double = 1.0
    @Published var undoCountdown: Int = 5
    @Published var selectedJobRecord: SwipeRecord? = nil // NEW: Selected job for detail view
    @Published var showJobDetail: Bool = false // NEW: Control detail view presentation

    private let dataPersistence = DataPersistence.shared
    private var undoTimer: Timer?
    private var progressTimer: Timer?
    private var countdownTimer: Timer?
    
    var filteredHistory: [SwipeRecord] {
        switch currentFilter {
        case .all:
            return swipeHistory
        case .liked:
            return swipeHistory.filter { $0.action == .like }
        case .disliked:
            return swipeHistory.filter { $0.action == .dislike }
        case .favorited:
            return swipeHistory.filter { $0.action == .favorite }
        }
    }
    
    init() {
        loadData()
        setupNotificationListener()
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
        undoTimer?.invalidate()
        progressTimer?.invalidate()
        countdownTimer?.invalidate()
    }
    
    private func setupNotificationListener() {
        NotificationCenter.default.addObserver(
            forName: .swipeHistoryDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.loadData()
        }
    }
    
    func loadData() {
        let stats = dataPersistence.getSwipeStatistics()
        likedCount = stats.likes
        dislikedCount = stats.dislikes
        favoritedCount = dataPersistence.getFavoritedJobs().count
        swipeHistory = dataPersistence.getSwipeHistory().reversed() // Most recent first
    }
    
    func refresh() {
        loadData()
    }
    
    func setFilter(_ filter: HistoryFilter) {
        if currentFilter == filter {
            // Toggle off if same filter is tapped
            currentFilter = .all
        } else {
            currentFilter = filter
        }
    }

    // MARK: - Job Selection

    func selectJob(record: SwipeRecord) {
        selectedJobRecord = record
        showJobDetail = true
    }

    func removeJobFromHistory(jobId: String) {
        dataPersistence.removeFromHistory(jobId: jobId)
        loadData()
    }

    // MARK: - Favorite Management
    
    func removeFromFavorites(record: SwipeRecord) {
        // Cancel any existing timers
        undoTimer?.invalidate()
        progressTimer?.invalidate()
        countdownTimer?.invalidate()
        
        // Set up the pending undo state
        pendingUndoJob = record
        showUndoSnackbar = true
        undoProgress = 1.0
        undoCountdown = 5
        
        // Remove the job from favorites in data persistence immediately
        dataPersistence.removeFromFavorites(jobId: record.jobId)
        
        // Update local state - remove from swipe history
        swipeHistory.removeAll { $0.timestamp == record.timestamp }
        
        // Refresh counts
        loadData()
        
        // Start progress countdown timer (updates every 0.1 seconds)
        let totalDuration: Double = 5.0
        let updateInterval: Double = 0.1
        let totalSteps = totalDuration / updateInterval
        var currentStep: Double = 0
        
        progressTimer = Timer.scheduledTimer(withTimeInterval: updateInterval, repeats: true) { [weak self] timer in
            currentStep += 1
            let progress = max(0, 1.0 - (currentStep / totalSteps))
            
            DispatchQueue.main.async {
                self?.undoProgress = progress
            }
            
            if currentStep >= totalSteps {
                timer.invalidate()
            }
        }
        
        // Start countdown timer (updates every second)
        var currentCountdown = 5
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            currentCountdown -= 1
            
            DispatchQueue.main.async {
                self?.undoCountdown = max(0, currentCountdown)
            }
            
            if currentCountdown <= 0 {
                timer.invalidate()
            }
        }
        
        // Schedule permanent removal after 5 seconds
        undoTimer = Timer.scheduledTimer(withTimeInterval: totalDuration, repeats: false) { [weak self] _ in
            self?.finalizeUnfavorite()
        }
    }
    
    func undoUnfavorite() {
        guard let job = pendingUndoJob else { return }
        
        // Cancel all timers
        undoTimer?.invalidate()
        progressTimer?.invalidate()
        countdownTimer?.invalidate()
        
        // Re-add the job to favorites
        dataPersistence.saveSwipe(
            jobId: job.jobId,
            action: .favorite,
            jobTitle: job.jobTitle,
            jobCompany: job.jobCompany
        )
        
        // Clear pending state
        pendingUndoJob = nil
        showUndoSnackbar = false
        undoProgress = 1.0
        undoCountdown = 5
        
        // Refresh the data
        loadData()
        
        // Notify other views that history changed
        NotificationCenter.default.post(name: .swipeHistoryDidChange, object: nil)
    }
    
    private func finalizeUnfavorite() {
        // Cancel all remaining timers if still running
        progressTimer?.invalidate()
        countdownTimer?.invalidate()
        
        // Clear the pending state
        pendingUndoJob = nil
        showUndoSnackbar = false
        undoProgress = 1.0
        undoCountdown = 5
        
        // Notify other views that history changed
        NotificationCenter.default.post(name: .swipeHistoryDidChange, object: nil)
    }
}

// MARK: - History View

struct HistoryView: View {
    @EnvironmentObject private var oauthService: OAuthService
    @StateObject private var historyViewModel = HistoryViewModel()
    
    var body: some View {
        NavigationView {
            ZStack {
                // Background gradient
                LinearGradient(
                    gradient: Gradient(colors: [Color.purple.opacity(0.1), Color.orange.opacity(0.1)]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                
                VStack(spacing: 20) {
                    // Header
                    VStack(spacing: 12) {
                        Image(systemName: "clock")
                            .font(.system(size: 50))
                            .foregroundColor(.orange)
                        
                        Text("История просмотров")
                            .font(.title)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)
                    }
                    .padding(.top, 40)
                    
                    // Statistics preview with filter functionality
                    HStack(spacing: 12) {
                        StatCard(
                            title: "Понравились",
                            count: historyViewModel.likedCount,
                            color: .green,
                            icon: "heart.fill",
                            isActive: historyViewModel.currentFilter == .liked
                        ) {
                            historyViewModel.setFilter(.liked)
                        }
                        
                        StatCard(
                            title: "Не подошли",
                            count: historyViewModel.dislikedCount,
                            color: .red,
                            icon: "xmark",
                            isActive: historyViewModel.currentFilter == .disliked
                        ) {
                            historyViewModel.setFilter(.disliked)
                        }
                        
                        StatCard(
                            title: "Избранные",
                            count: historyViewModel.favoritedCount,
                            color: .yellow,
                            icon: "star.fill",
                            isActive: historyViewModel.currentFilter == .favorited
                        ) {
                            historyViewModel.setFilter(.favorited)
                        }
                    }
                    .padding(.horizontal)
                    
                    // History content
                    if historyViewModel.swipeHistory.isEmpty {
                        // Placeholder content when no history at all
                        VStack(spacing: 16) {
                            Text("Здесь будет история всех просмотренных вакансий")
                                .font(.body)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                            
                            Text("Начните просматривать вакансии в разделе \"Поиск\"")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                        }
                        .padding(.vertical, 20)
                        .background(Color(.systemBackground).opacity(0.7))
                        .cornerRadius(16)
                        .padding(.horizontal)
                    } else if historyViewModel.filteredHistory.isEmpty {
                        // Placeholder when filter results are empty
                        VStack(spacing: 16) {
                            Image(systemName: {
                                switch historyViewModel.currentFilter {
                                case .liked: return "heart.slash"
                                case .disliked: return "xmark.circle"
                                case .favorited: return "star.slash"
                                default: return "questionmark.circle"
                                }
                            }())
                                .font(.system(size: 40))
                                .foregroundColor(.secondary)
                            
                            Text({
                                switch historyViewModel.currentFilter {
                                case .liked: return "Нет понравившихся вакансий"
                                case .disliked: return "Нет отклоненных вакансий"
                                case .favorited: return "Нет избранных вакансий"
                                default: return "Нет результатов"
                                }
                            }())
                                .font(.body)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                            
                            Button("Показать все") {
                                historyViewModel.setFilter(.all)
                            }
                            .foregroundColor(.orange)
                            .font(.subheadline)
                        }
                        .padding(.vertical, 20)
                        .background(Color(.systemBackground).opacity(0.7))
                        .cornerRadius(16)
                        .padding(.horizontal)
                    } else {
                        // History list
                        ScrollView {
                            LazyVStack(spacing: 12) {
                                ForEach(historyViewModel.filteredHistory, id: \.timestamp) { record in
                                    HistoryRow(
                                        record: record,
                                        onTap: {
                                            historyViewModel.selectJob(record: record)
                                        },
                                        onRemoveFromFavorites: { recordToRemove in
                                            historyViewModel.removeFromFavorites(record: recordToRemove)
                                        }
                                    )
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                    
                    Spacer()
                }
                
                // Undo snackbar
                if historyViewModel.showUndoSnackbar {
                    VStack {
                        Spacer()
                        
                        HStack(spacing: 10) {
                            // Circular countdown progress - moved to left
                            CircularProgressView(
                                progress: historyViewModel.undoProgress,
                                countdown: historyViewModel.undoCountdown
                            )
                            .frame(width: 24, height: 24)
                            
                            Text("Вакансия удалена")
                                .foregroundColor(.white)
                                .font(.subheadline)
                                .lineLimit(1)
                            
                            Spacer()
                            
                            Button("Отменить") {
                                historyViewModel.undoUnfavorite()
                            }
                            .foregroundColor(.orange)
                            .font(.subheadline.weight(.medium))
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .background(Color.black.opacity(0.9))
                        .cornerRadius(12)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 20)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .animation(.easeInOut(duration: 0.3), value: historyViewModel.showUndoSnackbar)
                }
            }
        }
        .navigationTitle("История")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            historyViewModel.refresh()
        }
        .fullScreenCover(isPresented: $historyViewModel.showJobDetail) {
            if let record = historyViewModel.selectedJobRecord {
                // Create a Job object from the SwipeRecord
                let job = Job(
                    id: record.jobId,
                    title: record.jobTitle,
                    company: record.jobCompany,
                    location: "",
                    salary: "",
                    description: "",
                    companyDescription: "",
                    requirements: [],
                    responsibilities: []
                )

                VacancyDetailFullScreen(
                    job: job,
                    isFavorited: DataPersistence.shared.isJobFavorited(record.jobId),
                    onDislike: {
                        DataPersistence.shared.saveSwipe(
                            jobId: record.jobId,
                            action: .dislike,
                            jobTitle: record.jobTitle,
                            jobCompany: record.jobCompany
                        )
                        historyViewModel.showJobDetail = false
                        historyViewModel.refresh()
                    },
                    onLike: {
                        DataPersistence.shared.saveSwipe(
                            jobId: record.jobId,
                            action: .like,
                            jobTitle: record.jobTitle,
                            jobCompany: record.jobCompany
                        )
                        historyViewModel.showJobDetail = false
                        historyViewModel.refresh()
                    },
                    onFavorite: {
                        DataPersistence.shared.saveSwipe(
                            jobId: record.jobId,
                            action: .favorite,
                            jobTitle: record.jobTitle,
                            jobCompany: record.jobCompany
                        )
                        historyViewModel.refresh()
                    },
                    onDismiss: {
                        historyViewModel.showJobDetail = false
                    },
                    isFromHistory: true,
                    onRemoveFromHistory: {
                        historyViewModel.removeJobFromHistory(jobId: record.jobId)
                    }
                )
            }
        }
    }
}

// MARK: - History Row

struct HistoryRow: View {
    let record: SwipeRecord
    let onTap: (() -> Void)?
    let onRemoveFromFavorites: ((SwipeRecord) -> Void)?

    init(
        record: SwipeRecord,
        onTap: (() -> Void)? = nil,
        onRemoveFromFavorites: ((SwipeRecord) -> Void)? = nil
    ) {
        self.record = record
        self.onTap = onTap
        self.onRemoveFromFavorites = onRemoveFromFavorites
    }

    var body: some View {
        Button(action: {
            onTap?()
        }) {
            HStack(spacing: 12) {
            // Action indicator
            Image(systemName: {
                switch record.action {
                case .like: return "heart.fill"
                case .dislike: return "xmark"
                case .favorite: return "star.fill"
                default: return "questionmark"
                }
            }())
                .foregroundColor({
                    switch record.action {
                    case .like: return .green
                    case .dislike: return .red
                    case .favorite: return .yellow
                    default: return .gray
                    }
                }())
                .font(.title2)
                .frame(width: 30)
            
            // Job details
            VStack(alignment: .leading, spacing: 4) {
                Text(record.jobTitle)
                    .font(.headline)
                    .foregroundColor(.primary)
                    .lineLimit(2)
                
                Text(record.jobCompany)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                
                Text(formatDate(record.timestamp))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
                Spacer()

                // Star button for favorited jobs
                if record.action == .favorite {
                    Button(action: {
                        onRemoveFromFavorites?(record)
                    }) {
                        Image(systemName: "star.fill")
                            .foregroundColor(.yellow)
                            .font(.title2)
                            .padding(8)
                            .background(Circle().fill(Color(.systemGray6)))
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding()
            .background(Color(.systemBackground).opacity(0.8))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

// MARK: - Stat Card

struct StatCard: View {
    let title: String
    let count: Int
    let color: Color
    let icon: String
    let isActive: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(isActive ? .white : color)
                
                Text("\(count)")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(isActive ? .white : color)
                
                Text(title)
                    .font(.caption)
                    .foregroundColor(isActive ? .white.opacity(0.9) : .secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(isActive ? color : color.opacity(0.1))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isActive ? color : Color.clear, lineWidth: 2)
            )
            .scaleEffect(isActive ? 1.05 : 1.0)
            .animation(.easeInOut(duration: 0.2), value: isActive)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Circular Progress View

struct CircularProgressView: View {
    let progress: Double
    let countdown: Int
    
    var body: some View {
        ZStack {
            // Background circle
            Circle()
                .stroke(Color.white.opacity(0.3), lineWidth: 2)
            
            // Progress circle
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    Color.white,
                    style: StrokeStyle(lineWidth: 2, lineCap: .round)
                )
                .rotationEffect(.degrees(-90)) // Start from top
                .animation(.linear(duration: 0.1), value: progress)
            
            // Countdown number in center
            Text("\(countdown)")
                .font(.caption.weight(.medium))
                .foregroundColor(.white)
                .animation(.none, value: countdown) // No animation for text changes
        }
    }
}

#Preview {
    HistoryView()
        .environmentObject(OAuthService.shared)
} 