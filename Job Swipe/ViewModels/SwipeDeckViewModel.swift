//
//  SwipeDeckViewModel.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import Foundation
import SwiftUI
import Combine

@MainActor
class SwipeDeckViewModel: ObservableObject {
    @Published var currentIndex: Int = 0
    @Published var swipeDirection: SwipeAction?
    @Published var lastSwipedJob: Job?
    @Published var hasLooped: Bool = false
    @Published var totalSwipes: Int = 0
    
    private var jobs: [Job] = []
    private let swipeThreshold: CGFloat = 100
    private let velocityThreshold: CGFloat = 300
    private let dataPersistence = DataPersistence.shared
    
    // ✨ New properties for auto-loading
    private let autoLoadThreshold = 8 // Load more when 8 jobs remaining
    private var lastAutoLoadIndex = -1 // Prevents duplicate requests
    var onAutoLoadMore: (() -> Void)? // Callback to notify JobViewModel
    
    // 🐞 Bug fix: Track swiped job IDs to prevent duplicates
    private var swipedJobIds: Set<String> = []
    
    // MARK: - Public Methods
    
    func setJobs(_ jobs: [Job]) {
        // 🐞 Bug fix: Filter out already-swiped jobs
        let unseenJobs = filterUnseenJobs(jobs)
        
        self.jobs = unseenJobs
        currentIndex = 0
        hasLooped = false
        lastAutoLoadIndex = -1 // Reset for new data
        updateTotalSwipeCount()
        updateSwipedJobIds()
        
        print("📝 Set \(jobs.count) total jobs, showing \(unseenJobs.count) unseen jobs")
    }
    
    // 🐞 Bug fix: New method to append jobs without showing already-swiped ones
    func appendNewJobs(_ newJobs: [Job]) {
        // Filter out jobs that have already been swiped
        let unseenNewJobs = filterUnseenJobs(newJobs)
        
        // Only append truly new jobs that we haven't seen before
        let currentJobIds = Set(jobs.map { $0.id })
        let filteredNewJobs = unseenNewJobs.filter { !currentJobIds.contains($0.id) }
        
        self.jobs.append(contentsOf: filteredNewJobs)
        updateSwipedJobIds()
        
        print("📝 Appended \(newJobs.count) new jobs, \(filteredNewJobs.count) are unseen and unique")
    }
    
    func evaluateSwipe(translation: CGSize, velocity: CGSize) -> SwipeAction? {
        let horizontalMovement = abs(translation.width)
        let horizontalVelocity = abs(velocity.width)
        
        // Check if swipe meets threshold criteria
        guard horizontalMovement > swipeThreshold || horizontalVelocity > velocityThreshold else {
            return nil
        }
        
        // Determine swipe direction
        if translation.width > 0 {
            print("👍 LIKE detected - translation: \(translation.width), velocity: \(velocity.width)")
            return .like
        } else {
            print("👎 DISLIKE detected - translation: \(translation.width), velocity: \(velocity.width)")
            return .dislike
        }
    }
    
    func handleSwipe(_ action: SwipeAction) {
        guard currentIndex < jobs.count else { return }
        
        let swipedJob = jobs[currentIndex]
        lastSwipedJob = swipedJob
        swipeDirection = action
        
        // 🐞 Bug fix: Track this job as swiped
        swipedJobIds.insert(swipedJob.id)
        
        // Log the swipe to persistent storage
        logSwipeAction(job: swipedJob, action: action)
        
        print("\(action.emoji) \(action.description): \(swipedJob.title) at \(swipedJob.company)")
        print("📊 Total swipes: \(totalSwipes)")
        
        // Move to next card
        nextCard()
    }
    
    func nextCard() {
        if currentIndex < jobs.count - 1 {
            currentIndex += 1
            hasLooped = false
            
            // ✨ Check if we need to auto-load more jobs
            checkAndTriggerAutoLoad()
        } else {
            // 🐞 Bug fix: Instead of looping, try to load more jobs
            print("🔄 Reached end of jobs - triggering auto-load")
            onAutoLoadMore?()
        }
    }
    
    // ✨ New method for checking auto-load
    private func checkAndTriggerAutoLoad() {
        let remainingJobs = jobs.count - currentIndex - 1
        
        // Load more if:
        // 1. Few jobs remaining (below threshold)
        // 2. Haven't already loaded at this position (prevents duplicates)
        if remainingJobs <= autoLoadThreshold && currentIndex > lastAutoLoadIndex {
            lastAutoLoadIndex = currentIndex
            
            print("🔄 Auto-loading more jobs - remaining: \(remainingJobs), current: \(currentIndex)")
            onAutoLoadMore?()
        }
    }
    
    func previousCard() {
        if currentIndex > 0 {
            currentIndex -= 1
            hasLooped = false
        }
    }
    
    // 🐞 Bug fix: Private helper methods for managing swiped jobs
    private func filterUnseenJobs(_ jobsToFilter: [Job]) -> [Job] {
        return jobsToFilter.filter { job in
            !dataPersistence.hasSwipedOnJob(job.id)
        }
    }
    
    private func updateSwipedJobIds() {
        // Update our local cache of swiped job IDs from persistent storage
        let allSwipedRecords = dataPersistence.getSwipeHistory()
        swipedJobIds = Set(allSwipedRecords.map { $0.jobId })
    }
    
    // MARK: - Computed Properties
    
    var currentJob: Job? {
        guard currentIndex < jobs.count else { return nil }
        return jobs[currentIndex]
    }
    
    var hasJobs: Bool {
        !jobs.isEmpty
    }
    
    var remainingJobs: Int {
        max(0, jobs.count - currentIndex)
    }
    
    var visibleJobs: [Job] {
        let maxVisible = 3
        let endIndex = min(currentIndex + maxVisible, jobs.count)
        let startIndex = min(currentIndex, jobs.count)
        return Array(jobs[startIndex..<endIndex])
    }
    
    var progressPercentage: Double {
        guard !jobs.isEmpty else { return 0 }
        return Double(currentIndex) / Double(jobs.count) * 100
    }
    
    var isOnLastJob: Bool {
        currentIndex == jobs.count - 1
    }
    
    var currentJobNumber: Int {
        currentIndex + 1
    }
    
    var totalJobs: Int {
        jobs.count
    }
    
    // MARK: - Button Actions
    
    func likeCurrentJob() {
        handleSwipe(.like)
    }
    
    func dislikeCurrentJob() {
        handleSwipe(.dislike)
    }
    
    func favoriteCurrentJob() {
        guard let currentJob = currentJob else { return }
        
        // Handle favorite action without moving to next job
        logSwipeAction(job: currentJob, action: .favorite)
        
        print("⭐ Favorited: \(currentJob.title) at \(currentJob.company)")
    }
    
    func undoLastSwipe() {
        if currentIndex > 0 {
            let previousJob = jobs[currentIndex - 1]
            
            // 🐞 Bug fix: Remove from swiped jobs when undoing
            swipedJobIds.remove(previousJob.id)
            
            // Log the undo action
            logSwipeAction(job: previousJob, action: .undo)
            
            currentIndex -= 1
            swipeDirection = .undo
            totalSwipes += 1
            hasLooped = false
            print("↶ Undo: Going back to previous job")
        } else if hasLooped && !jobs.isEmpty {
            // If we're at the beginning and have looped, go to the last job
            let lastJob = jobs[jobs.count - 1]
            
            // 🐞 Bug fix: Remove from swiped jobs when undoing
            swipedJobIds.remove(lastJob.id)
            
            // Log the undo action
            logSwipeAction(job: lastJob, action: .undo)
            
            currentIndex = jobs.count - 1
            swipeDirection = .undo
            totalSwipes += 1
            hasLooped = false
            print("↶ Undo: Going back to last job (was at beginning after loop)")
        }
    }
    
    // MARK: - Data Persistence Methods
    
    private func logSwipeAction(job: Job, action: SwipeAction) {
        dataPersistence.saveSwipe(
            jobId: job.id,
            action: action,
            jobTitle: job.title,
            jobCompany: job.company
        )
        
        // Update local swipe count
        updateTotalSwipeCount()
        
        // Notify observers that swipe history has changed
        NotificationCenter.default.post(name: .swipeHistoryDidChange, object: nil)
    }
    
    private func updateTotalSwipeCount() {
        totalSwipes = dataPersistence.getTotalSwipeCount()
    }
    
    // MARK: - Swipe History Access Methods
    
    /// Check if current job has been swiped before
    func hasSwipedOnCurrentJob() -> Bool {
        guard let currentJob = currentJob else { return false }
        return dataPersistence.hasSwipedOnJob(currentJob.id)
    }
    
    /// Get the last swipe action for current job
    func getLastSwipeActionForCurrentJob() -> SwipeAction? {
        guard let currentJob = currentJob else { return nil }
        return dataPersistence.getLastSwipeAction(for: currentJob.id)
    }
    
    /// Check if current job is liked
    func isCurrentJobLiked() -> Bool {
        guard let currentJob = currentJob else { return false }
        return dataPersistence.isJobLiked(currentJob.id)
    }
    
    /// Check if current job is disliked
    func isCurrentJobDisliked() -> Bool {
        guard let currentJob = currentJob else { return false }
        return dataPersistence.isJobDisliked(currentJob.id)
    }
    
    /// Check if current job is favorited
    func isCurrentJobFavorited() -> Bool {
        guard let currentJob = currentJob else { return false }
        return dataPersistence.isJobFavorited(currentJob.id)
    }
    
    /// Get swipe statistics
    func getSwipeStatistics() -> (total: Int, likes: Int, dislikes: Int, favorites: Int, undos: Int) {
        return dataPersistence.getSwipeStatistics()
    }
    
    /// Get all liked jobs
    func getLikedJobs() -> [SwipeRecord] {
        return dataPersistence.getSwipeHistory(for: .like)
    }
    
    /// Get all disliked jobs  
    func getDislikedJobs() -> [SwipeRecord] {
        return dataPersistence.getSwipeHistory(for: .dislike)
    }
    
    /// Get all favorited jobs
    func getFavoritedJobs() -> [SwipeRecord] {
        return dataPersistence.getSwipeHistory(for: .favorite)
    }
    
    // MARK: - Reset Methods
    
    func resetToBeginning() {
        currentIndex = 0
        hasLooped = false
        swipeDirection = nil
        lastSwipedJob = nil
        updateTotalSwipeCount()
        updateSwipedJobIds()
        print("🔄 Reset to beginning")
    }
    
    func clearAllSwipeHistory() {
        dataPersistence.clearSwipeHistory()
        swipedJobIds.removeAll()
        updateTotalSwipeCount()
        print("🗑️ Cleared all swipe history")
    }
} 