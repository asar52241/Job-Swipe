//
//  DataPersistence.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import Foundation

extension Notification.Name {
    static let swipeHistoryDidChange = Notification.Name("swipeHistoryDidChange")
}

// MARK: - Swipe Record Model

struct SwipeRecord: Codable {
    let jobId: String
    let action: SwipeAction
    let timestamp: Date
    let jobTitle: String
    let jobCompany: String
    
    init(jobId: String, action: SwipeAction, jobTitle: String, jobCompany: String) {
        self.jobId = jobId
        self.action = action
        self.timestamp = Date()
        self.jobTitle = jobTitle
        self.jobCompany = jobCompany
    }
}

// MARK: - Favorited Job Model

/// A favorited vacancy with the full `Job` payload so the Избранное segment can
/// render salary, logo, city and format without re-fetching from the API. The
/// plain favorited-IDs list (see `favoritedJobsKey`) stays the source of truth
/// for membership; this store mirrors it with the rich data for display.
struct FavoritedJob: Codable, Identifiable, Equatable {
    let job: Job
    let addedAt: Date
    var id: String { job.id }
}

// MARK: - Data Persistence Service

class DataPersistence {
    static let shared = DataPersistence()
    
    private let userDefaults = UserDefaults.standard
    private let swipeHistoryKey = "swipe_history"
    private let likedJobsKey = "liked_jobs"
    private let dislikedJobsKey = "disliked_jobs"
    private let favoritedJobsKey = "favorited_jobs"
    private let favoritedJobsDataKey = "favorited_jobs_data"
    
    private init() {}
    
    // MARK: - Swipe History Management
    
    /// Saves a swipe action to local storage
    func saveSwipe(jobId: String, action: SwipeAction, jobTitle: String, jobCompany: String) {
        let record = SwipeRecord(
            jobId: jobId,
            action: action,
            jobTitle: jobTitle,
            jobCompany: jobCompany
        )
        
        var history = getSwipeHistory()
        history.append(record)
        
        // Keep only the last 1000 swipes to avoid unlimited growth
        if history.count > 1000 {
            history = Array(history.suffix(1000))
        }
        
        saveSwipeHistory(history)
        updateJobLists(jobId: jobId, action: action)
        
        print("💾 Saved swipe: \(action.emoji) \(jobTitle) at \(jobCompany)")
    }
    
    /// Retrieves the complete swipe history
    func getSwipeHistory() -> [SwipeRecord] {
        guard let data = userDefaults.data(forKey: swipeHistoryKey) else {
            return []
        }
        
        do {
            let history = try JSONDecoder().decode([SwipeRecord].self, from: data)
            return history
        } catch {
            print("❌ Error decoding swipe history: \(error)")
            return []
        }
    }
    
    /// Gets swipe history for a specific action
    func getSwipeHistory(for action: SwipeAction) -> [SwipeRecord] {
        return getSwipeHistory().filter { $0.action == action }
    }
    
    /// Gets swipe history for a specific job
    func getSwipeHistory(for jobId: String) -> [SwipeRecord] {
        return getSwipeHistory().filter { $0.jobId == jobId }
    }
    
    /// Checks if a job has been swiped before
    func hasSwipedOnJob(_ jobId: String) -> Bool {
        return getSwipeHistory().contains { $0.jobId == jobId }
    }

    /// Checks if a job has been dismissed from the deck.
    /// Favorites do not dismiss a card, and undo makes the card eligible again.
    func hasDismissedJob(_ jobId: String) -> Bool {
        var isDismissed = false

        for record in getSwipeHistory(for: jobId) {
            switch record.action {
            case .like, .dislike:
                isDismissed = true
            case .undo:
                isDismissed = false
            case .favorite:
                break
            }
        }

        return isDismissed
    }

    /// Gets job IDs that should not be shown in the swipe deck anymore.
    func getDismissedJobIds() -> Set<String> {
        var dismissedByJobId: [String: Bool] = [:]

        for record in getSwipeHistory() {
            switch record.action {
            case .like, .dislike:
                dismissedByJobId[record.jobId] = true
            case .undo:
                dismissedByJobId[record.jobId] = false
            case .favorite:
                break
            }
        }

        return Set(dismissedByJobId.compactMap { $0.value ? $0.key : nil })
    }
    
    /// Gets the last swipe action for a job
    func getLastSwipeAction(for jobId: String) -> SwipeAction? {
        return getSwipeHistory(for: jobId).last?.action
    }
    
    // MARK: - Job Lists Management
    
    /// Gets all liked job IDs
    func getLikedJobs() -> [String] {
        return userDefaults.stringArray(forKey: likedJobsKey) ?? []
    }
    
    /// Gets all disliked job IDs
    func getDislikedJobs() -> [String] {
        return userDefaults.stringArray(forKey: dislikedJobsKey) ?? []
    }
    
    /// Gets all favorited job IDs
    func getFavoritedJobs() -> [String] {
        return userDefaults.stringArray(forKey: favoritedJobsKey) ?? []
    }
    
    /// Checks if a job is liked
    func isJobLiked(_ jobId: String) -> Bool {
        return getLikedJobs().contains(jobId)
    }
    
    /// Checks if a job is disliked
    func isJobDisliked(_ jobId: String) -> Bool {
        return getDislikedJobs().contains(jobId)
    }
    
    /// Checks if a job is favorited
    func isJobFavorited(_ jobId: String) -> Bool {
        return getFavoritedJobs().contains(jobId)
    }

    // MARK: - Favorited Job Objects (rich payload for the Избранное segment)

    /// Returns favorited vacancies with their full `Job` payload, newest first.
    /// Filtered to entries still present in the favorited-IDs source of truth so a
    /// stale object can never outlive an un-favorite.
    func getFavoritedJobObjects() -> [FavoritedJob] {
        let ids = Set(getFavoritedJobs())
        return loadFavoritedJobObjects()
            .filter { ids.contains($0.id) }
            .sorted { $0.addedAt > $1.addedAt }
    }

    /// Mirrors the favorited-IDs toggle with the rich-object store. Call right
    /// after a `.favorite` swipe is logged, passing the resulting membership.
    func syncFavoritedJobObject(_ job: Job, isFavorited: Bool) {
        var items = loadFavoritedJobObjects()
        items.removeAll { $0.id == job.id }
        if isFavorited {
            items.insert(FavoritedJob(job: job, addedAt: Date()), at: 0)
            if items.count > 1000 { items = Array(items.prefix(1000)) }
        }
        saveFavoritedJobObjects(items)
    }

    /// Removes a job from favorites and updates swipe history
    func removeFromFavorites(jobId: String) {
        var favoritedJobs = getFavoritedJobs()
        favoritedJobs.removeAll { $0 == jobId }
        userDefaults.set(favoritedJobs, forKey: favoritedJobsKey)

        // Drop the rich payload so the Избранное segment refreshes immediately.
        var objects = loadFavoritedJobObjects()
        objects.removeAll { $0.id == jobId }
        saveFavoritedJobObjects(objects)

        // Also remove the favorite SwipeRecord from history
        var history = getSwipeHistory()
        history.removeAll { $0.jobId == jobId && $0.action == .favorite }
        saveSwipeHistory(history)

        NotificationCenter.default.post(name: .swipeHistoryDidChange, object: nil)

        print("🗑️ Removed job \(jobId) from favorites")
    }

    /// Re-adds a favorite removed via `removeFromFavorites`, preserving its
    /// original `addedAt` so undo restores the list exactly as it was.
    func restoreFavorite(_ favorite: FavoritedJob) {
        var favoritedJobs = getFavoritedJobs()
        if !favoritedJobs.contains(favorite.id) {
            favoritedJobs.append(favorite.id)
            userDefaults.set(favoritedJobs, forKey: favoritedJobsKey)
        }

        var objects = loadFavoritedJobObjects()
        objects.removeAll { $0.id == favorite.id }
        objects.append(favorite) // getFavoritedJobObjects() re-sorts by addedAt
        saveFavoritedJobObjects(objects)

        var history = getSwipeHistory()
        if !history.contains(where: { $0.jobId == favorite.id && $0.action == .favorite }) {
            history.append(SwipeRecord(jobId: favorite.id, action: .favorite,
                                       jobTitle: favorite.job.title, jobCompany: favorite.job.company))
            saveSwipeHistory(history)
        }

        NotificationCenter.default.post(name: .swipeHistoryDidChange, object: nil)
    }

    /// Removes a job completely from history (used when job is deleted/unavailable)
    func removeFromHistory(jobId: String) {
        // Remove from all job lists
        var likedJobs = getLikedJobs()
        var dislikedJobs = getDislikedJobs()
        var favoritedJobs = getFavoritedJobs()

        likedJobs.removeAll { $0 == jobId }
        dislikedJobs.removeAll { $0 == jobId }
        favoritedJobs.removeAll { $0 == jobId }

        userDefaults.set(likedJobs, forKey: likedJobsKey)
        userDefaults.set(dislikedJobs, forKey: dislikedJobsKey)
        userDefaults.set(favoritedJobs, forKey: favoritedJobsKey)

        // Drop the rich favorite payload too.
        var favoriteObjects = loadFavoritedJobObjects()
        favoriteObjects.removeAll { $0.id == jobId }
        saveFavoritedJobObjects(favoriteObjects)

        // Remove all SwipeRecords for this job from history
        var history = getSwipeHistory()
        history.removeAll { $0.jobId == jobId }
        saveSwipeHistory(history)

        // Notify observers
        NotificationCenter.default.post(name: .swipeHistoryDidChange, object: nil)

        print("🗑️ Completely removed job \(jobId) from history")
    }
    
    // MARK: - Statistics
    
    /// Gets total number of swipes
    func getTotalSwipeCount() -> Int {
        return getSwipeHistory().count
    }
    
    /// Gets count of swipes for a specific action
    func getSwipeCount(for action: SwipeAction) -> Int {
        return getSwipeHistory(for: action).count
    }
    
    /// Gets swipe statistics
    func getSwipeStatistics() -> (total: Int, likes: Int, dislikes: Int, favorites: Int, undos: Int) {
        let history = getSwipeHistory()
        let likes = history.filter { $0.action == .like }.count
        let dislikes = history.filter { $0.action == .dislike }.count
        let favorites = history.filter { $0.action == .favorite }.count
        let undos = history.filter { $0.action == .undo }.count
        
        return (total: history.count, likes: likes, dislikes: dislikes, favorites: favorites, undos: undos)
    }
    
    // MARK: - Data Management
    
    /// Clears all swipe history
    func clearSwipeHistory() {
        userDefaults.removeObject(forKey: swipeHistoryKey)
        userDefaults.removeObject(forKey: likedJobsKey)
        userDefaults.removeObject(forKey: dislikedJobsKey)
        userDefaults.removeObject(forKey: favoritedJobsKey)
        userDefaults.removeObject(forKey: favoritedJobsDataKey)
        print("🗑️ Cleared all swipe history")
    }
    
    /// Exports swipe history as JSON string (for debugging/analytics)
    func exportSwipeHistory() -> String? {
        let history = getSwipeHistory()
        
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = .prettyPrinted
            
            let data = try encoder.encode(history)
            return String(data: data, encoding: .utf8)
        } catch {
            print("❌ Error exporting swipe history: \(error)")
            return nil
        }
    }
    
    // MARK: - Private Helper Methods
    
    private func saveSwipeHistory(_ history: [SwipeRecord]) {
        do {
            let data = try JSONEncoder().encode(history)
            userDefaults.set(data, forKey: swipeHistoryKey)
        } catch {
            print("❌ Error saving swipe history: \(error)")
        }
    }

    private func loadFavoritedJobObjects() -> [FavoritedJob] {
        guard let data = userDefaults.data(forKey: favoritedJobsDataKey) else { return [] }
        do {
            return try JSONDecoder().decode([FavoritedJob].self, from: data)
        } catch {
            print("❌ Error decoding favorited job objects: \(error)")
            return []
        }
    }

    private func saveFavoritedJobObjects(_ items: [FavoritedJob]) {
        do {
            let data = try JSONEncoder().encode(items)
            userDefaults.set(data, forKey: favoritedJobsDataKey)
        } catch {
            print("❌ Error saving favorited job objects: \(error)")
        }
    }
    
    private func updateJobLists(jobId: String, action: SwipeAction) {
        var likedJobs = getLikedJobs()
        var dislikedJobs = getDislikedJobs()
        var favoritedJobs = getFavoritedJobs()

        // For favorite action, we only toggle the favorite status
        // and don't remove from other lists since favorites don't dismiss jobs
        switch action {
        case .like:
            // Remove from disliked list if present
            dislikedJobs.removeAll { $0 == jobId }
            // Add to liked list
            if !likedJobs.contains(jobId) {
                likedJobs.append(jobId)
            }
        case .dislike:
            // Remove from liked list if present
            likedJobs.removeAll { $0 == jobId }
            // Add to disliked list
            if !dislikedJobs.contains(jobId) {
                dislikedJobs.append(jobId)
            }
        case .favorite:
            // Toggle favorite status
            if favoritedJobs.contains(jobId) {
                favoritedJobs.removeAll { $0 == jobId }
            } else {
                favoritedJobs.append(jobId)
            }
        case .undo:
            // Undo reopens the card, so remove the last dismissive state from quick lists.
            likedJobs.removeAll { $0 == jobId }
            dislikedJobs.removeAll { $0 == jobId }
        }

        // 🐞 Bug fix: cap quick-lookup arrays alongside the bounded swipe history
        // (1000 records). Without this they grow indefinitely and serialize larger
        // and larger UserDefaults values.
        let maxJobIds = 1000
        if likedJobs.count > maxJobIds { likedJobs = Array(likedJobs.suffix(maxJobIds)) }
        if dislikedJobs.count > maxJobIds { dislikedJobs = Array(dislikedJobs.suffix(maxJobIds)) }
        if favoritedJobs.count > maxJobIds { favoritedJobs = Array(favoritedJobs.suffix(maxJobIds)) }

        userDefaults.set(likedJobs, forKey: likedJobsKey)
        userDefaults.set(dislikedJobs, forKey: dislikedJobsKey)
        userDefaults.set(favoritedJobs, forKey: favoritedJobsKey)
    }
} 
