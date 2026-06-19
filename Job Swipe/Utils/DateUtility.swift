//
//  DateUtility.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.11.2025.
//

import Foundation

struct DateUtility {

    /// Parses an ISO8601 date string and returns a Date object
    /// - Parameter dateString: ISO8601 formatted date string
    /// - Returns: Date object or nil if parsing fails
    static func parseISODate(_ dateString: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        if let date = formatter.date(from: dateString) {
            return date
        }

        // Fallback: try without fractional seconds
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: dateString)
    }

    /// Returns a relative time string based on the time difference
    /// - Parameter date: The date to compare against current time
    /// - Returns: Localized relative time string (e.g., "Just posted", "Posted 2 hours ago")
    static func relativeTimeString(from date: Date) -> String {
        // Less than 1 hour keeps the bespoke wording; everything else is handled by
        // RelativeDateTimeFormatter, which produces Russian plural forms for free.
        if Date().timeIntervalSince(date) < 3600 {
            return "Только что опубликовано"
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.unitsStyle = .full
        return "Опубликовано \(formatter.localizedString(for: date, relativeTo: Date()))"
    }

    /// Formats a date for tooltip display (DD.MM.YYYY, HH:MM)
    /// - Parameter date: The date to format
    /// - Returns: Formatted date string
    static func exactDateTimeString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd.MM.yyyy, HH:mm"
        formatter.locale = Locale(identifier: "ru_RU")
        return formatter.string(from: date)
    }

    /// Determines if a job should display the "New" badge (less than 48 hours old)
    /// - Parameter date: The posting date
    /// - Returns: True if the job was posted less than 48 hours ago
    static func isNewJob(_ date: Date) -> Bool {
        let now = Date()
        let timeInterval = now.timeIntervalSince(date)
        let hours = timeInterval / 3600
        return hours < 48
    }
}
