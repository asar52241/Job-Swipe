//
//  SwipeDeckView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import SwiftUI
import Combine

struct SwipeDeckView: View {
    let jobs: [Job]
    let onAutoLoadMore: (() -> Void)? // ✨ New callback parameter
    let canLoadMore: Bool
    let isLoadingMore: Bool
    @StateObject private var swipeDeckViewModel = SwipeDeckViewModel()
    
    private let maxVisibleCards = 3
    private let cardHeight: CGFloat = 500
    private let cardWidth: CGFloat = 350
    
    // State for managing programmatic swipes
    @State private var programmaticSwipeTrigger: SwipeAction?
    
    // 🐞 Bug fix: Track previous jobs to detect append vs replace
    @State private var previousJobs: [Job] = []

    // MARK: - Full-Screen Presentation State
    let cardNamespace: Namespace.ID
    @State private var selectedJob: Job? // Using item-based presentation instead of bool
    @State private var applyToastMessage: String?
    @State private var isApplyToastError: Bool = false
    @State private var submittedJobIds: Set<String> = []
    @State private var externalApplyPrompt: ExternalApplyPrompt?
    @State private var externalSafariUrl: IdentifiedURL?
    
    init(
        jobs: [Job],
        cardNamespace: Namespace.ID,
        canLoadMore: Bool = false,
        isLoadingMore: Bool = false,
        onAutoLoadMore: (() -> Void)? = nil
    ) {
        self.jobs = jobs
        self.cardNamespace = cardNamespace
        self.canLoadMore = canLoadMore
        self.isLoadingMore = isLoadingMore
        self.onAutoLoadMore = onAutoLoadMore
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Cards area
            GeometryReader { geometry in
                ZStack {
                    if swipeDeckViewModel.hasCurrentCard {
                        ForEach(Array(swipeDeckViewModel.visibleJobs.enumerated()), id: \.element.id) { index, job in
                            JobCardView(
                                job: job,
                                onSwipe: { action in
                                    handleSwipeAction(action)
                                },
                                externalSwipeTrigger: index == 0 ? programmaticSwipeTrigger : nil,
                                isInteractive: index == 0,
                                onTap: {
                                    guard index == 0 else { return }
                                    // Set selectedJob - this will trigger fullScreenCover(item:)
                                    selectedJob = job
                                }
                            )
                            .matchedGeometryEffect(id: job.id, in: cardNamespace)
                            .frame(width: cardWidth, height: cardHeight)
                            .scaleEffect(scaleForCard(at: index))
                            .offset(y: offsetForCard(at: index))
                            .zIndex(Double(maxVisibleCards - index))
                            .opacity(opacityForCard(at: index))
                            .allowsHitTesting(index == 0)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        EmptyDeckView(
                            canLoadMore: canLoadMore,
                            isLoading: isLoadingMore,
                            onLoadMore: onAutoLoadMore,
                            onShowViewedAgain: jobs.isEmpty ? nil : {
                                swipeDeckViewModel.showViewedJobsAgain(jobs)
                            }
                        )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    
                    // Expanded overlay moved to root overlay
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            
            // Bottom buttons
            if swipeDeckViewModel.hasCurrentCard {
                BottomButtonsView(
                    onLike: { handleButtonSwipe(.like) },
                    onPass: { handleButtonSwipe(.dislike) },
                    onFavorite: { handleButtonSwipe(.favorite) },
                    isFavorited: swipeDeckViewModel.isCurrentJobFavorited(),
                    onUndo: swipeDeckViewModel.currentIndex > 0 ? { handleButtonSwipe(.undo) } : nil
                )
            }
        }

        .overlay(alignment: .top) {
            if let applyToastMessage {
                ApplyToastView(text: applyToastMessage, isError: isApplyToastError)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(2000)
            }
        }
        .onAppear {
            updateJobsInViewModel(jobs, isInitialLoad: true)
        }
        .onChange(of: jobs) { oldJobs, newJobs in
            updateJobsInViewModel(newJobs, isInitialLoad: false)
        }
        .onChange(of: isLoadingMore) { oldValue, newValue in
            guard oldValue && !newValue else { return }
            requestMoreJobsIfNeeded()
        }
        .onChange(of: canLoadMore) { oldValue, newValue in
            guard newValue else { return }
            requestMoreJobsIfNeeded()
        }
        .onChange(of: programmaticSwipeTrigger) { oldValue, newValue in
            // Reset trigger after it's been processed
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                programmaticSwipeTrigger = nil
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
            SafariView(url: item.url)
                .ignoresSafeArea()
        }
        .fullScreenCover(item: $selectedJob) { job in
            // 🐞 Bug fix: Using item-based presentation prevents race condition
            // Now the view only appears when selectedJob has a valid value
            VacancyDetailFullScreen(
                job: job,
                isFavorited: swipeDeckViewModel.isJobFavorited(job.id),
                onDislike: {
                    selectedJob = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        handleButtonSwipe(.dislike)
                    }
                },
                onLike: {
                    selectedJob = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        handleButtonSwipe(.like)
                    }
                },
                onFavorite: {
                    swipeDeckViewModel.toggleFavorite(for: job)
                },
                onDismiss: {
                    selectedJob = nil
                }
            )
        }
    }
    
    // 🐞 Bug fix: Intelligent job updating method
    private func updateJobsInViewModel(_ newJobs: [Job], isInitialLoad: Bool) {
        defer {
            previousJobs = newJobs
        }
        
        if isInitialLoad {
            // Initial load - use setJobs
            swipeDeckViewModel.setJobs(newJobs)
            swipeDeckViewModel.onAutoLoadMore = onAutoLoadMore
            print("🔄 Initial load: \(newJobs.count) jobs")
            requestMoreJobsIfNeeded()
            return
        }
        
        // Detect if this is an append operation (new jobs added to existing ones)
        let isAppendOperation = detectAppendOperation(previousJobs: previousJobs, newJobs: newJobs)
        
        if isAppendOperation {
            // Extract only the newly added jobs
            let appendedJobs = Array(newJobs.suffix(newJobs.count - previousJobs.count))
            swipeDeckViewModel.appendNewJobs(appendedJobs)
            print("📈 Detected append: \(appendedJobs.count) new jobs added")
        } else {
            // Complete replacement - use setJobs
            swipeDeckViewModel.setJobs(newJobs)
            print("🔄 Complete replacement: \(newJobs.count) jobs")
        }

        requestMoreJobsIfNeeded()
    }

    private func requestMoreJobsIfNeeded() {
        guard !swipeDeckViewModel.hasCurrentCard else { return }
        guard canLoadMore && !isLoadingMore else { return }

        print("🔄 Deck has no visible jobs, requesting the next API page")
        onAutoLoadMore?()
    }
    
    // 🐞 Bug fix: Detect if new jobs array is an append operation
    private func detectAppendOperation(previousJobs: [Job], newJobs: [Job]) -> Bool {
        // Must have more jobs than before
        guard newJobs.count > previousJobs.count else { return false }
        
        // Must have previous jobs
        guard !previousJobs.isEmpty else { return false }
        
        // Check if the beginning of newJobs matches previousJobs
        let previousJobIds = previousJobs.map { $0.id }
        let newJobsPrefix = Array(newJobs.prefix(previousJobs.count)).map { $0.id }
        
        return previousJobIds == newJobsPrefix
    }
    
    // MARK: - Swipe Handling
    
    private func handleSwipeAction(_ action: SwipeAction) {
        let jobToApply = action == .like ? swipeDeckViewModel.currentJob : nil

        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
            swipeDeckViewModel.handleSwipe(action)
        }

        if let jobToApply {
            submitApplication(for: jobToApply)
        }
    }
    
    private func handleButtonSwipe(_ action: SwipeAction) {
        switch action {
        case .like, .dislike:
            let jobToApply = action == .like ? swipeDeckViewModel.currentJob : nil

            // Trigger programmatic swipe animation on the top card (visual first)
            programmaticSwipeTrigger = action
            
            // Apply business logic slightly after to keep animation in sync with gesture flow
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                    swipeDeckViewModel.handleSwipe(action)
                }
            }
            if let jobToApply {
                submitApplication(for: jobToApply)
            }
            print("🎯 Button triggered \(action.emoji) \(action.description) - Animation starting")
        case .favorite:
            // Handle favorite action without moving to next job
            swipeDeckViewModel.favoriteCurrentJob()
            print("🎯 Button triggered ⭐ Favorite")
        case .undo:
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                swipeDeckViewModel.undoLastSwipe()
            }
            print("🎯 Button triggered ↶ Undo")
        }
    }

    private func submitApplication(for job: Job) {
        // 🐞 Bug fix: skip if an application for this job is already in flight or sent.
        // Prevents double-submission when the user taps Like twice before the
        // delayed handleSwipe() advances currentIndex.
        guard !submittedJobIds.contains(job.id) else {
            print("⚠️ Skipping duplicate application for \(job.id)")
            return
        }
        submittedJobIds.insert(job.id)

        // Proactive check: vacancy already has a known external URL — skip the API entirely.
        // SuperJob sometimes accepts /send_cv_on_vacancy/ for questionnaire-required vacancies,
        // so we must not rely solely on the API rejecting the request.
        if job.externalApplyUrl != nil {
            if let prompt = ExternalApplyPrompt(job: job, candidateUrl: nil) {
                externalApplyPrompt = prompt
            } else {
                submittedJobIds.remove(job.id)
                showApplyToast("Эта вакансия требует анкеты на сайте работодателя", isError: true)
            }
            print("ℹ️ Proactive external application for \(job.id), url=\(job.externalApplyUrl ?? "nil")")
            return
        }

        Task {
            do {
                _ = try await APIService.shared.applyToJob(vacancyId: job.id, message: nil)
                await MainActor.run {
                    showApplyToast("Отклик отправлен", isError: false)
                }
            } catch APIError.requiresExternalApplication(let url) {
                await MainActor.run {
                    if let prompt = ExternalApplyPrompt(job: job, candidateUrl: url) {
                        externalApplyPrompt = prompt
                    } else {
                        submittedJobIds.remove(job.id)
                        showApplyToast("Эта вакансия требует анкеты на сайте работодателя", isError: true)
                    }
                }
                print("ℹ️ External application required for \(job.id), url=\(url ?? "nil")")
            } catch {
                await MainActor.run {
                    submittedJobIds.remove(job.id)
                    showApplyToast(error.localizedDescription, isError: true)
                }
                print("❌ Failed to apply to job: \(error)")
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
    
    // MARK: - Card Styling Methods
    
    private func scaleForCard(at index: Int) -> CGFloat {
        switch index {
        case 0: return 1.0          // Top card - full size
        case 1: return 0.95         // Second card - slightly smaller
        case 2: return 0.9          // Third card - even smaller
        default: return 0.85
        }
    }
    
    private func offsetForCard(at index: Int) -> CGFloat {
        switch index {
        case 0: return 0            // Top card - no offset
        case 1: return 10           // Second card - slight offset
        case 2: return 20           // Third card - more offset
        default: return 30
        }
    }
    
    private func opacityForCard(at index: Int) -> Double {
        switch index {
        case 0: return 1.0          // Top card - fully visible
        case 1: return 0.8          // Second card - slightly transparent
        case 2: return 0.6          // Third card - more transparent
        default: return 0.4
        }
    }
    
    // MARK: - Public Methods for External Button Controls (Legacy)
    
    func likeCurrentJob() {
        handleButtonSwipe(.like)
    }
    
    func dislikeCurrentJob() {
        handleButtonSwipe(.dislike)
    }
    
    func undoLastSwipe() {
        handleButtonSwipe(.undo)
    }
    
    // MARK: - Computed Properties
    
    var currentJob: Job? {
        swipeDeckViewModel.currentJob
    }
    
    var remainingJobs: Int {
        swipeDeckViewModel.remainingJobs
    }
    
    var hasJobs: Bool {
        swipeDeckViewModel.hasJobs
    }
}

private struct EmptyDeckView: View {
    let canLoadMore: Bool
    let isLoading: Bool
    let onLoadMore: (() -> Void)?
    let onShowViewedAgain: (() -> Void)?

    var body: some View {
        VStack(spacing: 16) {
            if isLoading {
                ProgressView()
                    .tint(NeonTheme.accent)
                    .scaleEffect(1.35)
                    .padding(.bottom, 4)
            } else {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 46, weight: .medium))
                    .foregroundColor(NeonTheme.accent)
            }

            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(NeonTheme.text)

            Text(message)
                .font(.system(size: 14))
                .foregroundColor(NeonTheme.muted)
                .multilineTextAlignment(.center)

            if canLoadMore, let onLoadMore, !isLoading {
                Button("Загрузить ещё", action: onLoadMore)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(NeonTheme.accentText)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(NeonTheme.accent)
                    .clipShape(Capsule())
                    .padding(.top, 4)
            } else if let onShowViewedAgain, !isLoading {
                Button("Показать снова", action: onShowViewedAgain)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(NeonTheme.accentText)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(NeonTheme.accent)
                    .clipShape(Capsule())
                    .padding(.top, 4)
            }
        }
        .padding(.horizontal, 24)
    }

    private var title: String {
        if isLoading {
            return "Ищем еще вакансии"
        }

        return canLoadMore ? "Новых вакансий пока нет" : "На сегодня всё"
    }

    private var message: String {
        if isLoading {
            return "Текущая выдача уже просмотрена, загружаем следующую."
        }

        return canLoadMore
            ? "Все вакансии из текущей выдачи уже просмотрены."
            : "Мы расширили поиск до смежных вакансий и просмотрели всё, что есть в SuperJob по вашим параметрам. Загляните позже — появятся свежие."
    }
}

// MARK: - Toast View
private struct ApplyToastView: View {
    let text: String
    let isError: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "paperplane.fill")
                .foregroundColor(isError ? .white : NeonTheme.accentText)
            Text(text)
                .foregroundColor(isError ? .white : NeonTheme.accentText)
                .font(.subheadline)
                .fontWeight(.semibold)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(isError ? NeonTheme.passRed.opacity(0.9) : NeonTheme.accent.opacity(0.9))
        .cornerRadius(12)
        .padding(.top, 10)
    }
}



#Preview {
    @Previewable @Namespace var previewNamespace
    SwipeDeckView(
        jobs: [
            Job(id: "1", title: "iOS Developer", company: "TechCorp", location: "SF", salary: "$120K", description: "Great role", companyDescription: "Tech company", requirements: [], responsibilities: []),
            Job(id: "2", title: "Senior Engineer", company: "StartupXYZ", location: "Remote", salary: "$140K", description: "Amazing opportunity", companyDescription: "Startup company", requirements: [], responsibilities: []),
            Job(id: "3", title: "Frontend Dev", company: "Design Studio", location: "NYC", salary: "$100K", description: "Creative role", companyDescription: "Design agency", requirements: [], responsibilities: [])
        ],
        cardNamespace: previewNamespace,
        onAutoLoadMore: nil
    )
    .padding()
} 
