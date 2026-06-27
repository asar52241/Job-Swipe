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
        let companyDescription = buildCompanyDescription(for: vacancy)

        // 🔍 DEBUG logo
        print("🖼️ LOGO id=\(vacancy.id) firm=\(vacancy.firmName ?? "-") client_logo=\(vacancy.clientLogo ?? "nil") client.link_logo=\(vacancy.client?.linkLogo ?? "nil") → resolved=\(vacancy.logoUrl ?? "nil")")

        return Job(
            id: vacancy.id,
            title: vacancy.profession,
            company: vacancy.firmName ?? "Компания не указана",
            location: vacancy.town?.title ?? "Город не указан",
            salary: formatSalary(vacancy),
            description: description,
            companyDescription: companyDescription,
            requirements: requirements,
            responsibilities: responsibilities,
            companyLogo: vacancy.logoUrl,
            employmentType: vacancy.typeOfWork?.title,
            experience: vacancy.experience?.title,
            postedDate: isoString(fromUnixTime: vacancy.datePublished),
            schedule: vacancy.typeOfWork?.title,
            workFormat: shortWorkFormat(vacancy.placeOfWork?.title),
            workScheduleByDays: nil,
            metro: vacancy.metro?.first?.title,
            trusted: nil,
            externalApplyUrl: vacancy.externalUrl,
            superJobUrl: vacancy.link
        )
    }

    // ponytail: SuperJob place-of-work titles are wordy; shorten the verbose "не имеет значения" case.
    private func shortWorkFormat(_ title: String?) -> String? {
        guard let title else { return nil }
        if title.lowercased().contains("не имеет значения") { return "Любой формат" }
        return title
    }

    private func formatSalary(_ vacancy: SuperJobVacancy) -> String {
        let currency = currencySymbol(vacancy.currency)

        if vacancy.agreement == true {
            return "По договоренности"
        }

        if let from = vacancy.paymentFrom, from > 0, let to = vacancy.paymentTo, to > 0 {
            let k = from >= 1000 || to >= 1000
            return "\(compactAmount(from)) - \(compactAmount(to))\(k ? " тыс" : "") \(currency)"
        }

        if let from = vacancy.paymentFrom, from > 0 {
            return "от \(compactSalary(from)) \(currency)"
        }

        if let to = vacancy.paymentTo, to > 0 {
            return "до \(compactSalary(to)) \(currency)"
        }

        if let payment = vacancy.payment, payment > 0 {
            return "\(compactSalary(payment)) \(currency)"
        }

        return "Зарплата не указана"
    }

    /// Compact a money value to thousands: 92000 -> "92", 850 -> "850".
    /// The "тыс" unit is written once by the caller so ranges read "92 - 150 тыс".
    private func compactAmount(_ value: Int) -> String {
        value >= 1000 ? String(value / 1000) : String(value)
    }

    /// Single value with its own unit: 92000 -> "92 тыс", 850 -> "850".
    private func compactSalary(_ value: Int) -> String {
        value >= 1000 ? "\(value / 1000) тыс" : String(value)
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

        if let workOverview = extractOverviewText(
            from: vacancy.work,
            firmName: vacancy.firmName,
            profession: vacancy.profession
        ) {
            appendUnique(workOverview, to: &parts)
        }

        if let candidatOverview = extractOverviewText(
            from: vacancy.candidat,
            firmName: vacancy.firmName,
            profession: vacancy.profession
        ) {
            appendUnique(candidatOverview, to: &parts)
        }

        if parts.isEmpty,
           let work = cleanText(vacancy.work),
           !work.isEmpty,
           !containsVacancySectionHeadings(vacancy.work) {
            appendUnique(work, to: &parts)
        }

        return parts.joined(separator: "\n\n")
    }

    private func buildCompanyDescription(for vacancy: SuperJobVacancy) -> String {
        var parts: [String] = []

        if let intro = extractIntroText(from: vacancy.candidat),
           isLikelyCompanyIntro(intro, firmName: vacancy.firmName),
           !isLikelyRoleIntro(intro, profession: vacancy.profession) {
            appendUnique(intro, to: &parts)
        }

        if let companySection = extractSectionText(from: vacancy.candidat, section: .company) {
            appendUnique(companySection, to: &parts)
        }

        if let firmActivity = cleanText(vacancy.firmActivity), !firmActivity.isEmpty {
            appendUnique(firmActivity, to: &parts)
        }

        return parts.isEmpty ? "Информация о компании недоступна" : parts.joined(separator: "\n\n")
    }

    private func extractListItems(from text: String?) -> [String] {
        guard let rawText = text, !rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return []
        }

        let htmlItems = extractHTMLListItems(from: rawText)
        if !htmlItems.isEmpty {
            return htmlItems
                .map(cleanListItem)
                .filter { !$0.isEmpty }
        }

        guard let text = cleanText(rawText), !text.isEmpty else {
            return []
        }

        let bulletMarkers = ["•", "●", "○", "■", "□", "▪", "▫", "–", "—", "*"]
        for marker in bulletMarkers where text.contains(marker) {
            return text
                .components(separatedBy: marker)
                .map(cleanListItem)
                .filter { !$0.isEmpty }
        }

        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if lines.count > 1 {
            return lines
                .map(cleanListItem)
                .filter { !$0.isEmpty }
        }

        return [cleanListItem(text)].filter { !$0.isEmpty }
    }

    private func cleanListItem(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let regex = try? NSRegularExpression(
            pattern: "^(?:[•●○■□▪▫·*\\-–—]+|[oO])\\s+",
            options: []
        ) else {
            return trimmed
        }

        let range = NSRange(location: 0, length: trimmed.utf16.count)
        return regex
            .stringByReplacingMatches(in: trimmed, options: [], range: range, withTemplate: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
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

    private func extractOverviewText(from rawText: String?, firmName: String?, profession: String?) -> String? {
        var parts: [String] = []

        if let intro = extractIntroText(from: rawText),
           isLikelyRoleIntro(intro, profession: profession) || !isLikelyCompanyIntro(intro, firmName: firmName) {
            appendUnique(intro, to: &parts)
        }

        if let overviewSection = extractSectionText(from: rawText, section: .overview) {
            appendUnique(overviewSection, to: &parts)
        }

        let overview = parts.joined(separator: "\n\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return overview.isEmpty ? nil : overview
    }

    private func extractIntroText(from rawText: String?) -> String? {
        guard let text = cleanText(rawText), !text.isEmpty else {
            return nil
        }

        guard let firstHeading = headingMatches(in: text, headings: VacancyTextSection.allHeadings).first else {
            return text
        }

        guard firstHeading.range.location > 0,
              let range = Range(NSRange(location: 0, length: firstHeading.range.location), in: text) else {
            return nil
        }

        let intro = String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
        return intro.isEmpty ? nil : intro
    }

    private func isLikelyCompanyIntro(_ text: String, firmName: String?) -> Bool {
        let normalizedText = normalizeComparableText(text)

        if let firmName, !firmName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let normalizedFirmName = normalizeComparableText(firmName)
            if normalizedText.contains(normalizedFirmName) {
                return true
            }
        }

        let companyMarkers = [
            "компания",
            "группа",
            "холдинг",
            "работодатель",
            "бренд",
            "мы ведущий",
            "мы российский",
            "мы международный",
            "мы федеральный"
        ]

        return companyMarkers.contains { normalizedText.contains($0) }
    }

    private func isLikelyRoleIntro(_ text: String, profession: String?) -> Bool {
        let normalizedText = normalizeComparableText(text)
        let roleMarkers = [
            "приглашает",
            "присоединиться",
            "в роли",
            "на роль",
            "на позицию",
            "вакансия",
            "ищем"
        ]

        if roleMarkers.contains(where: { normalizedText.contains($0) }) {
            return true
        }

        if let profession, !profession.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let normalizedProfession = normalizeComparableText(profession)
            return normalizedText.contains(normalizedProfession)
        }

        return false
    }

    private func appendUnique(_ value: String, to parts: inout [String]) {
        let normalizedValue = normalizeComparableText(value)
        guard !normalizedValue.isEmpty else {
            return
        }

        if parts.contains(where: { existing in
            let normalizedExisting = normalizeComparableText(existing)
            return normalizedExisting == normalizedValue ||
                normalizedExisting.contains(normalizedValue) ||
                normalizedValue.contains(normalizedExisting)
        }) {
            return
        }

        parts.append(value)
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
                pattern: "(?:^|\\n)\\s*(?:[•*\\-–—]\\s*)?(?:\(alternatives))(?:\\s+[^\\n:]{0,40})?(?:\\s*[:：]|\\s*(?=\\n|$))",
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
        return section.headings.contains { knownHeading in
            let normalized = normalizeHeading(knownHeading)
            return matchedHeading == normalized || matchedHeading.hasPrefix(normalized + " ")
        }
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

    private func normalizeComparableText(_ text: String) -> String {
        collapseWhitespace(
            in: text
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        )
        .lowercased()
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

    private func isoString(fromUnixTime timestamp: Int?) -> String? {
        guard let timestamp, timestamp > 0 else { return nil }
        return ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: TimeInterval(timestamp)))
    }
}

private enum VacancyTextSection {
    case overview
    case company
    case requirements
    case responsibilities

    var headings: [String] {
        switch self {
        case .overview:
            return [
                "Описание вакансии",
                "О вакансии",
                "О роли",
                "О позиции",
                "О проекте",
                "О продукте",
                "Роль",
                "Позиция"
            ]
        case .company:
            return [
                "О компании",
                "О работодателе",
                "О бренде",
                "О нас"
            ]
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
                "Ключевые навыки",
                "Профессиональные навыки",
                "Необходимые навыки",
                "Навыки",
                "Опыт работы",
                "Релевантный опыт",
                "Опыт",
                "Наши ожидания от кандидата",
                "Наши ожидания",
                "Что мы ожидаем",
                "Что мы ищем",
                "Что для этого понадобится",
                "Что для этого нужно",
                "Что потребуется",
                "Что понадобится",
                "Для нас ценно",
                "Нам ценно",
                "Для нас важно",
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
                "Предстоящие задачи",
                "Что предстоит делать",
                "Чем предстоит заниматься",
                "Чем нужно заниматься",
                "Обязанности",
                "Задачи"
            ]
        }
    }

    static var allHeadings: [String] {
        VacancyTextSection.company.headings +
        VacancyTextSection.overview.headings +
        VacancyTextSection.requirements.headings +
        VacancyTextSection.responsibilities.headings +
        [
            "Будет преимуществом",
            "Будет плюсом",
            "Мы предлагаем",
            "Что мы предлагаем",
            "Что мы предлагаем для комфортной работы",
            "Когда вы с нами",
            "Условия работы",
            "Условия",
            "Преимущества",
            "О программе",
            "О стажировке",
            "Типичный день",
            "Мероприятия",
            "Возможности",
            "Что вас ждет",
            "Наши ценности",
            "Ценности"
        ]
    }
}
