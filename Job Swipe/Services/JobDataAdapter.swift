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
        let requirements = extractSectionListItems(
            from: vacancy.candidat,
            section: .requirements,
            fallbackToWholeText: true
        )
        let responsibilitiesFromWork = extractSectionListItems(
            from: vacancy.work,
            section: .responsibilities,
            fallbackToWholeText: true
        )
        let responsibilities = responsibilitiesFromWork.isEmpty
            ? extractSectionListItems(from: vacancy.candidat, section: .responsibilities, fallbackToWholeText: false)
            : responsibilitiesFromWork
        let description = buildDescription(for: vacancy)

        return Job(
            id: vacancy.id,
            title: vacancy.profession,
            company: vacancy.firmName ?? "Компания не указана",
            location: vacancy.town?.title ?? "Город не указан",
            salary: formatSalary(vacancy),
            description: description,
            companyDescription: cleanText(vacancy.firmActivity) ?? "Информация о компании недоступна",
            requirements: requirements,
            responsibilities: responsibilities,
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

        let bulletMarkers = ["•", "●", "○", "■", "□", "▪", "▫", "–", "—", "*"]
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

    private func extractSectionListItems(
        from rawText: String?,
        section: VacancyTextSection,
        fallbackToWholeText: Bool
    ) -> [String] {
        if let sectionText = extractSectionText(from: rawText, section: section) {
            return extractListItems(from: sectionText)
        }

        guard fallbackToWholeText else {
            return []
        }

        if containsVacancySectionHeadings(rawText) {
            return []
        }

        return extractListItems(from: rawText)
    }

    private func extractSectionText(from rawText: String?, section: VacancyTextSection) -> String? {
        guard let text = cleanText(rawText), !text.isEmpty else {
            return nil
        }

        let allMatches = headingMatches(in: text, headings: VacancyTextSection.allHeadings)
        guard !allMatches.isEmpty else {
            return nil
        }

        let parts = allMatches.enumerated().compactMap { index, match -> String? in
            guard headingMatch(match, in: text, belongsTo: section) else {
                return nil
            }

            let sectionStart = match.range.location + match.range.length
            let sectionEnd = allMatches.indices.contains(index + 1)
                ? allMatches[index + 1].range.location
                : text.utf16.count

            guard sectionEnd > sectionStart,
                  let range = Range(NSRange(location: sectionStart, length: sectionEnd - sectionStart), in: text) else {
                return nil
            }

            let sectionText = String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            return sectionText.isEmpty ? nil : sectionText
        }

        let sectionText = parts.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return sectionText.isEmpty ? nil : sectionText
    }

    private func containsVacancySectionHeadings(_ rawText: String?) -> Bool {
        guard let text = cleanText(rawText) else {
            return false
        }

        return !headingMatches(in: text, headings: VacancyTextSection.allHeadings).isEmpty
    }

    private func headingMatches(in text: String, headings: [String]) -> [NSTextCheckingResult] {
        let alternatives = headings
            .sorted { $0.count > $1.count }
            .map {
                NSRegularExpression
                    .escapedPattern(for: $0)
                    .replacingOccurrences(of: "\\ ", with: "\\s+")
            }
            .joined(separator: "|")

        guard !alternatives.isEmpty,
              let regex = try? NSRegularExpression(
                pattern: "(?:^|\\n)\\s*(?:[•*\\-–—]\\s*)?(?:\(alternatives))(?:\\s*[:：]|\\s*(?=\\n|$))",
                options: [.caseInsensitive]
              ) else {
            return []
        }

        let range = NSRange(location: 0, length: text.utf16.count)
        return regex.matches(in: text, options: [], range: range)
    }

    private func headingMatch(
        _ match: NSTextCheckingResult,
        in text: String,
        belongsTo section: VacancyTextSection
    ) -> Bool {
        guard let range = Range(match.range, in: text) else {
            return false
        }

        let matchedHeading = normalizeHeading(String(text[range]))
        return section.headings.contains { normalizeHeading($0) == matchedHeading }
    }

    private func normalizeHeading(_ heading: String) -> String {
        let trimmed = heading
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let withoutMarkers: String
        if let regex = try? NSRegularExpression(pattern: "^[\\s•*\\-–—]+|\\s*[:：]\\s*$", options: []) {
            let range = NSRange(location: 0, length: trimmed.utf16.count)
            withoutMarkers = regex.stringByReplacingMatches(in: trimmed, options: [], range: range, withTemplate: "")
        } else {
            withoutMarkers = trimmed
        }

        return collapseWhitespace(in: withoutMarkers).lowercased()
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
        let blockBreaks = [
            ("<br\\s*/?>", "\n"),
            ("<li[^>]*>", "\n• "),
            ("</(p|div|section|article|h[1-6]|li|ul|ol)>", "\n")
        ]

        for (pattern, replacement) in blockBreaks {
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                let range = NSRange(location: 0, length: cleanedText.utf16.count)
                cleanedText = regex.stringByReplacingMatches(in: cleanedText, options: [], range: range, withTemplate: replacement)
            }
        }

        if let regex = try? NSRegularExpression(pattern: "<[^>]+>", options: .caseInsensitive) {
            let range = NSRange(location: 0, length: cleanedText.utf16.count)
            cleanedText = regex.stringByReplacingMatches(in: cleanedText, options: [], range: range, withTemplate: "")
        }

        cleanedText = cleanedText
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&ndash;", with: "–")
            .replacingOccurrences(of: "&mdash;", with: "—")
            .replacingOccurrences(of: "&bull;", with: "•")
            .replacingOccurrences(of: "&laquo;", with: "«")
            .replacingOccurrences(of: "&raquo;", with: "»")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return normalizeWhitespacePreservingLineBreaks(cleanedText)
    }

    private func normalizeWhitespacePreservingLineBreaks(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: .newlines)
            .map { collapseWhitespace(in: $0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    private func collapseWhitespace(in text: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: "[\\t ]+", options: []) else {
            return text
        }

        let range = NSRange(location: 0, length: text.utf16.count)
        return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: " ")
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

private enum VacancyTextSection {
    case requirements
    case responsibilities

    var headings: [String] {
        switch self {
        case .requirements:
            return [
                "Базовые требования",
                "Основные требования",
                "Минимальные требования",
                "Обязательные требования",
                "Желательные требования",
                "Предпочтительные требования",
                "Требования к кандидату",
                "Квалификационные требования",
                "Пожелания к кандидату",
                "Профессиональные требования",
                "Необходимые навыки",
                "Наши ожидания",
                "Что мы ожидаем",
                "Что мы ищем",
                "Квалификация",
                "Кого мы ищем",
                "Нам важно",
                "Требования"
            ]
        case .responsibilities:
            return [
                "Ключевые обязанности",
                "Основные обязанности",
                "Функциональные обязанности",
                "Ваши задачи",
                "Что предстоит делать",
                "Чем предстоит заниматься",
                "Чем нужно заниматься",
                "Обязанности",
                "Задачи"
            ]
        }
    }

    static var allHeadings: [String] {
        [
            "О компании",
            "О работодателе",
            "О бренде",
            "О нас",
            "О роли",
            "О позиции",
            "Роль",
            "Позиция",
            "Мы предлагаем",
            "Что мы предлагаем",
            "Условия работы",
            "Условия",
            "Преимущества",
            "О программе",
            "О стажировке",
            "Типичный день",
            "Мероприятия",
            "Возможности",
            "Что вас ждет"
        ] + VacancyTextSection.requirements.headings + VacancyTextSection.responsibilities.headings
    }
}
