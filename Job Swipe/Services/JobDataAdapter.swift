import Foundation

final class JobDataAdapter {
    static let shared = JobDataAdapter()
    private init() {}

    func convertJobSearchResponse(_ response: JobSearchResponse) -> [Job] {
        response.items.map { convertSuperJobVacancy($0) }
    }

    func convertJobDetail(_ jobDetail: JobDetail) -> Job {
        convertSuperJobVacancy(jobDetail)
    }

    func convertSuperJobVacancy(_ vacancy: SuperJobVacancy) -> Job {
        let description = buildDescription(for: vacancy)

        return Job(
            id: vacancy.id,
            title: vacancy.profession,
            company: vacancy.firmName ?? "Компания не указана",
            location: vacancy.town?.title ?? "Город не указан",
            salary: formatSalary(vacancy),
            description: description,
            companyDescription: cleanText(vacancy.firmActivity) ?? "Информация о компании недоступна",
            requirements: extractListItems(from: vacancy.candidat),
            responsibilities: extractListItems(from: vacancy.work),
            companyLogo: vacancy.clientLogo,
            employmentType: vacancy.typeOfWork?.title,
            experience: vacancy.experience?.title,
            postedDate: isoString(fromUnixTime: vacancy.datePublished),
            schedule: vacancy.typeOfWork?.title,
            workFormat: vacancy.placeOfWork?.title,
            workScheduleByDays: nil,
            metro: vacancy.metro?.first?.title,
            trusted: nil
        )
    }

    private func formatSalary(_ vacancy: SuperJobVacancy) -> String {
        let currency = currencySymbol(vacancy.currency)

        if vacancy.agreement == true {
            return "По договоренности"
        }

        if let from = vacancy.paymentFrom, from > 0, let to = vacancy.paymentTo, to > 0 {
            return "\(formatNumber(from)) - \(formatNumber(to)) \(currency)"
        }

        if let from = vacancy.paymentFrom, from > 0 {
            return "от \(formatNumber(from)) \(currency)"
        }

        if let to = vacancy.paymentTo, to > 0 {
            return "до \(formatNumber(to)) \(currency)"
        }

        if let payment = vacancy.payment, payment > 0 {
            return "\(formatNumber(payment)) \(currency)"
        }

        return "Зарплата не указана"
    }

    private func currencySymbol(_ currency: String?) -> String {
        switch currency?.lowercased() {
        case "rub", "rur":
            return "₽"
        case "uah":
            return "₴"
        case "uzs":
            return "сум"
        case let value?:
            return value.uppercased()
        case nil:
            return "₽"
        }
    }

    private func buildDescription(for vacancy: SuperJobVacancy) -> String {
        var parts: [String] = []

        if let work = cleanText(vacancy.work), !work.isEmpty {
            parts.append("Обязанности:\n\(work)")
        }

        if let candidat = cleanText(vacancy.candidat), !candidat.isEmpty {
            parts.append("Требования:\n\(candidat)")
        }

        return parts.isEmpty ? "Описание не указано" : parts.joined(separator: "\n\n")
    }

    private func extractListItems(from text: String?) -> [String] {
        guard let rawText = text, !rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return []
        }

        let htmlItems = extractHTMLListItems(from: rawText)
        if !htmlItems.isEmpty {
            return htmlItems
        }

        guard let text = cleanText(rawText), !text.isEmpty else {
            return []
        }

        let bulletMarkers = ["•", "●", "○", "■", "□", "▪", "▫", "–", "—"]
        for marker in bulletMarkers where text.contains(marker) {
            return text
                .components(separatedBy: marker)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }

        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if lines.count > 1 {
            return lines
        }

        return [text]
    }

    private func extractHTMLListItems(from text: String) -> [String] {
        let pattern = "<li[^>]*>(.*?)</li>"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else {
            return []
        }

        let range = NSRange(location: 0, length: text.utf16.count)
        return regex.matches(in: text, options: [], range: range).compactMap { match in
            guard match.numberOfRanges > 1,
                  let swiftRange = Range(match.range(at: 1), in: text) else {
                return nil
            }

            let item = cleanHTMLTags(String(text[swiftRange]))
            return item.isEmpty ? nil : item
        }
    }

    private func cleanText(_ text: String?) -> String? {
        guard let text else { return nil }
        let withoutScripts = removeScriptsAndStyles(text)
        let cleaned = cleanHTMLTags(withoutScripts)
        return cleaned.isEmpty ? nil : cleaned
    }

    private func removeScriptsAndStyles(_ html: String) -> String {
        var result = html
        for pattern in ["<script[^>]*>.*?</script>", "<style[^>]*>.*?</style>"] {
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) {
                let range = NSRange(location: 0, length: result.utf16.count)
                result = regex.stringByReplacingMatches(in: result, options: [], range: range, withTemplate: "")
            }
        }
        return result
    }

    private func cleanHTMLTags(_ text: String) -> String {
        var cleanedText = text
        if let regex = try? NSRegularExpression(pattern: "<[^>]+>", options: .caseInsensitive) {
            let range = NSRange(location: 0, length: cleanedText.utf16.count)
            cleanedText = regex.stringByReplacingMatches(in: cleanedText, options: [], range: range, withTemplate: "")
        }

        return cleanedText
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func formatNumber(_ number: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        return formatter.string(from: NSNumber(value: number)) ?? String(number)
    }

    private func isoString(fromUnixTime timestamp: Int?) -> String? {
        guard let timestamp, timestamp > 0 else { return nil }
        return ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: TimeInterval(timestamp)))
    }
}
