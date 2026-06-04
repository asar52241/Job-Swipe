//
//  Chat.swift
//  Job Swipe
//
//  Created by Claude Code on 08.12.2025.
//

import Foundation

/// Represents a conversation thread with an employer about a specific vacancy
struct Chat: Codable, Identifiable, Equatable {
    let id: String
    let vacancyId: String
    let vacancyName: String
    let employerName: String
    let employerLogoUrl: String?
    let lastMessage: String?
    let lastMessageDate: Date?
    let unreadCount: Int
    /// Outcome of the application behind this thread. Drives the rejection
    /// design in ChatView (and lets us tell «Отказ» from a generic «Ответ»).
    let status: ApplicationStatus

    init(
        id: String,
        vacancyId: String,
        vacancyName: String,
        employerName: String,
        employerLogoUrl: String? = nil,
        lastMessage: String? = nil,
        lastMessageDate: Date? = nil,
        unreadCount: Int = 0,
        status: ApplicationStatus = .sent
    ) {
        self.id = id
        self.vacancyId = vacancyId
        self.vacancyName = vacancyName
        self.employerName = employerName
        self.employerLogoUrl = employerLogoUrl
        self.lastMessage = lastMessage
        self.lastMessageDate = lastMessageDate
        self.unreadCount = unreadCount
        self.status = status
    }

    /// Formatted time string for last message (e.g., "14:30", "Вчера", "21 ноя")
    var formattedLastMessageTime: String {
        guard let date = lastMessageDate else { return "" }

        let calendar = Calendar.current
        let now = Date()

        // Today - show time
        if calendar.isDateInToday(date) {
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm"
            return formatter.string(from: date)
        }

        // Yesterday
        if calendar.isDateInYesterday(date) {
            return "Вчера"
        }

        // This year - show day and month
        if calendar.component(.year, from: date) == calendar.component(.year, from: now) {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "ru_RU")
            formatter.dateFormat = "d MMM"
            return formatter.string(from: date)
        }

        // Other years - show full date
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "d MMM yyyy"
        return formatter.string(from: date)
    }
}
