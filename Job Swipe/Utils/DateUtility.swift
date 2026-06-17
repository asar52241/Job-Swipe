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
        let now = Date()
        let timeInterval = now.timeIntervalSince(date)

        // Convert to hours
        let hours = Int(timeInterval / 3600)

        // Less than 1 hour
        if hours < 1 {
            return "Только что опубликовано"
        }

        // Less than 24 hours
        if hours < 24 {
            let hoursWord = pluralizeRussian(count: hours, singular: "час", few: "часа", many: "часов")
            return "Опубликовано \(hours) \(hoursWord) назад"
        }

        // Convert to days
        let days = Int(timeInterval / 86400)

        // 1 day (yesterday)
        if days == 1 {
            return "Опубликовано вчера"
        }

        // 2-30 days
        if days <= 30 {
            let daysWord = pluralizeRussian(count: days, singular: "день", few: "дня", many: "дней")
            return "Опубликовано \(days) \(daysWord) назад"
        }

        // More than 30 days
        return "Опубликовано более месяца назад"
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

    /// Helper function for Russian plural forms
    /// - Parameters:
    ///   - count: The number to pluralize
    ///   - singular: Singular form (1: "час")
    ///   - few: Few form (2-4: "часа")
    ///   - many: Many form (5+: "часов")
    /// - Returns: Correct plural form
    private static func pluralizeRussian(count: Int, singular: String, few: String, many: String) -> String {
        let mod10 = count % 10
        let mod100 = count % 100

        if mod10 == 1 && mod100 != 11 {
            return singular
        } else if mod10 >= 2 && mod10 <= 4 && (mod100 < 10 || mod100 >= 20) {
            return few
        } else {
            return many
        }
    }
}
