import Foundation

final class JobDataAdapter {
    static let shared = JobDataAdapter()
    private init() {}
    
    func convertJobSearchResponse(_ response: JobSearchResponse) -> [Job] {
        return response.items.map { convertHHJob($0) }
    }
    
    func convertHHJob(_ hhJob: HHJob) -> Job {
        return Job(
            id: hhJob.id,
            title: hhJob.name,
            company: hhJob.employer.name,
            location: hhJob.area.name,
            salary: formatSalary(hhJob.salary),
            description: formatDescription(hhJob.snippet),
            companyDescription: "Информация о компании недоступна",
            requirements: extractRequirements(hhJob.snippet),
            responsibilities: extractResponsibilities(hhJob.snippet),
            companyLogo: hhJob.employer.logoUrls?.small ?? hhJob.employer.logoUrls?.original,
            employmentType: hhJob.employment?.name,
            experience: hhJob.experience?.name,
            postedDate: hhJob.publishedAt,
            schedule: hhJob.schedule?.name,
            workFormat: hhJob.workFormat?.first?.name,
            workScheduleByDays: hhJob.workScheduleByDays?.first?.name,
            trusted: hhJob.employer.trusted
        )
    }
    
    func convertJobDetail(_ jobDetail: JobDetail) -> Job {
        // Priority: Use branded_description if available, fallback to description
        let sourceHTML = jobDetail.brandedDescription ?? jobDetail.description

        let (jobDescription, companyInfo) = separateJobAndCompanyInfo(sourceHTML)

        // Extract requirements and responsibilities from the full description HTML
        let (requirements, responsibilities) = extractRequirementsAndResponsibilitiesFromDescription(sourceHTML)

        return Job(
            id: jobDetail.id,
            title: jobDetail.name,
            company: jobDetail.employer.name,
            location: jobDetail.area.name,
            salary: formatSalary(jobDetail.salary),
            description: jobDescription,
            companyDescription: companyInfo,
            requirements: requirements,
            responsibilities: responsibilities,
            companyLogo: jobDetail.employer.logoUrls?.small ?? jobDetail.employer.logoUrls?.original,
            employmentType: jobDetail.employment?.name,
            experience: jobDetail.experience?.name,
            postedDate: jobDetail.publishedAt,
            schedule: jobDetail.schedule?.name,
            workFormat: jobDetail.workFormat?.first?.name,
            workScheduleByDays: jobDetail.workScheduleByDays?.first?.name,
            trusted: jobDetail.employer.trusted
        )
    }
    
    private func separateJobAndCompanyInfo(_ fullDescription: String) -> (jobDescription: String, companyInfo: String) {
        let cleanDescription = cleanHTMLDescription(fullDescription)
        
        let companyKeywords = [
            "о компании", "о нас", "компания", "мы предлагаем", "наша компания",
            "about company", "about us", "company", "we offer", "our company"
        ]
        
        let lines = cleanDescription.components(separatedBy: .newlines)
        var companyLines: [String] = []
        var jobLines: [String] = []
        var isCompanySection = false
        
        for line in lines {
            let lowercaseLine = line.lowercased()
            
            if companyKeywords.contains(where: { lowercaseLine.contains($0) }) {
                isCompanySection = true
                companyLines.append(line)
                continue
            }
            
            let jobKeywords = ["требования", "обязанности", "задачи", "responsibilities", "requirements", "duties"]
            if jobKeywords.contains(where: { lowercaseLine.contains($0) }) {
                isCompanySection = false
                jobLines.append(line)
                continue
            }
            
            if isCompanySection {
                companyLines.append(line)
            } else {
                jobLines.append(line)
            }
        }
        
        let companyInfo = companyLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        let jobInfo = jobLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        
        if companyInfo.isEmpty {
            return (jobInfo.isEmpty ? cleanDescription : jobInfo, "Информация о компании недоступна")
        }
        
        return (jobInfo.isEmpty ? "Описание вакансии недоступно" : jobInfo, companyInfo)
    }
    
    private func formatSalary(_ salary: HHSalary?) -> String {
        guard let salary = salary else {
            return "Зарплата не указана"
        }
        
        let currency = salary.currency == "RUR" ? "₽" : salary.currency
        let grossText = salary.gross == true ? " до вычета налогов" : " на руки"
        
        switch (salary.from, salary.to) {
        case let (from?, to?):
            return "\(formatNumber(from)) - \(formatNumber(to)) \(currency)\(grossText)"
        case let (from?, nil):
            return "от \(formatNumber(from)) \(currency)\(grossText)"
        case let (nil, to?):
            return "до \(formatNumber(to)) \(currency)\(grossText)"
        case (nil, nil):
            return "Зарплата не указана"
        }
    }
    
    private func formatNumber(_ number: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        return formatter.string(from: NSNumber(value: number)) ?? String(number)
    }
    
    private func formatDescription(_ snippet: HHSnippet?) -> String {
        var parts: [String] = []
        
        if let requirement = snippet?.requirement, !requirement.isEmpty {
            parts.append("Требования: \(cleanHTMLTags(requirement))")
        }
        
        if let responsibility = snippet?.responsibility, !responsibility.isEmpty {
            parts.append("Обязанности: \(cleanHTMLTags(responsibility))")
        }
        
        return parts.isEmpty ? "Описание не указано" : parts.joined(separator: "\n\n")
    }
    
    private func extractRequirements(_ snippet: HHSnippet?) -> [String] {
        guard let requirement = snippet?.requirement, !requirement.isEmpty else {
            return []
        }

        return extractListItems(from: requirement)
    }
    
    private func extractResponsibilities(_ snippet: HHSnippet?) -> [String] {
        guard let responsibility = snippet?.responsibility, !responsibility.isEmpty else {
            return []
        }

        return extractListItems(from: responsibility)
    }

    /// Extracts requirements and responsibilities from full HTML description
    private func extractRequirementsAndResponsibilitiesFromDescription(_ htmlDescription: String) -> (requirements: [String], responsibilities: [String]) {
        var requirements: [String] = []
        var responsibilities: [String] = []

        // IMPORTANT: Clean HTML from <script> and <style> tags BEFORE parsing
        let cleanedHTML = removeScriptsAndStyles(htmlDescription)

        // DEBUG: Log cleaned HTML
        print("🔍 [JobDataAdapter] Cleaned HTML length: \(cleanedHTML.count)")
        if cleanedHTML.count < 2000 {
            print("🔍 [JobDataAdapter] Cleaned HTML: \(cleanedHTML)")
        } else {
            print("🔍 [JobDataAdapter] Cleaned HTML (first 500 chars): \(String(cleanedHTML.prefix(500)))")
        }

        // Keywords for identifying sections (case-insensitive)
        let requirementKeywords = ["требования", "требование", "мы ожидаем", "необходимо", "требуется", "нужно знать", "ключевые навыки", "requirements", "required skills", "qualifications"]
        let responsibilityKeywords = ["обязанности", "обязанность", "задачи", "вы будете", "предстоит", "responsibilities", "duties", "tasks", "you will"]

        // Try to split HTML by sections using headings and keywords
        let sections = extractSectionsFromHTML(cleanedHTML)
        print("🔍 [JobDataAdapter] Found \(sections.count) sections")

        for (index, section) in sections.enumerated() {
            let lowerTitle = section.title.lowercased()
            let lowerContent = section.content.lowercased()

            print("🔍 [JobDataAdapter] Section \(index): title='\(section.title)', content length=\(section.content.count)")

            // Check if this section is about requirements
            if requirementKeywords.contains(where: { lowerTitle.contains($0) }) {
                let items = extractListItems(from: section.content)
                print("🔍 [JobDataAdapter] Found \(items.count) requirement items from title match")
                requirements.append(contentsOf: items)
            }
            // Check if this section is about responsibilities
            else if responsibilityKeywords.contains(where: { lowerTitle.contains($0) }) {
                let items = extractListItems(from: section.content)
                print("🔍 [JobDataAdapter] Found \(items.count) responsibility items from title match")
                responsibilities.append(contentsOf: items)
            }
            // Fallback: check content itself for keywords if title doesn't match
            else if requirementKeywords.contains(where: { lowerContent.contains($0) }) && requirements.isEmpty {
                let items = extractListItems(from: section.content)
                print("🔍 [JobDataAdapter] Found \(items.count) requirement items from content match")
                requirements.append(contentsOf: items)
            }
            else if responsibilityKeywords.contains(where: { lowerContent.contains($0) }) && responsibilities.isEmpty {
                let items = extractListItems(from: section.content)
                print("🔍 [JobDataAdapter] Found \(items.count) responsibility items from content match")
                responsibilities.append(contentsOf: items)
            }
        }

        // If nothing found, extract all lists from HTML and split them
        if requirements.isEmpty && responsibilities.isEmpty {
            print("🔍 [JobDataAdapter] No sections matched keywords, using fallback extraction")
            let allLists = extractListItems(from: cleanedHTML)

            // Try to intelligently split: first half as responsibilities, second half as requirements
            // This is a heuristic - typically job descriptions list responsibilities first, then requirements
            if allLists.count > 0 {
                print("🔍 [JobDataAdapter] Fallback extracted \(allLists.count) items total")
                let midPoint = allLists.count / 2
                if midPoint > 0 {
                    responsibilities = Array(allLists[0..<midPoint])
                    requirements = Array(allLists[midPoint..<allLists.count])
                    print("🔍 [JobDataAdapter] Split into \(responsibilities.count) responsibilities and \(requirements.count) requirements")
                } else {
                    // If only one item, put it in responsibilities
                    responsibilities = allLists
                    print("🔍 [JobDataAdapter] Only 1 item, putting in responsibilities")
                }
            }
        }

        print("🔍 [JobDataAdapter] FINAL: \(requirements.count) requirements, \(responsibilities.count) responsibilities")
        return (requirements, responsibilities)
    }

    /// Extracts sections from HTML based on headings and structure
    private func extractSectionsFromHTML(_ html: String) -> [(title: String, content: String)] {
        var sections: [(title: String, content: String)] = []

        // Pattern to match headings (h1-h6, p with strong/b tags) and following content
        // This regex finds headings and captures content until the next heading
        let headingPattern = "<(?:h[1-6]|p|strong|b)[^>]*>([^<]+)</(?:h[1-6]|p|strong|b)>"

        guard let headingRegex = try? NSRegularExpression(pattern: headingPattern, options: [.caseInsensitive]) else {
            // Fallback: treat entire HTML as one section
            return [("", html)]
        }

        let range = NSRange(location: 0, length: html.utf16.count)
        let headingMatches = headingRegex.matches(in: html, options: [], range: range)

        // If no headings found, try to extract lists directly
        if headingMatches.isEmpty {
            return extractSectionsFromLists(html)
        }

        // Process each heading and its content
        for (index, match) in headingMatches.enumerated() {
            guard match.numberOfRanges > 1 else { continue }

            // Extract heading title
            let titleRange = match.range(at: 1)
            guard let titleSwiftRange = Range(titleRange, in: html) else { continue }
            let title = String(html[titleSwiftRange]).trimmingCharacters(in: .whitespacesAndNewlines)

            // Find content between this heading and the next one
            let contentStart = match.range.upperBound
            let contentEnd: Int

            if index < headingMatches.count - 1 {
                contentEnd = headingMatches[index + 1].range.lowerBound
            } else {
                contentEnd = html.utf16.count
            }

            let contentRange = NSRange(location: contentStart, length: contentEnd - contentStart)
            guard let contentSwiftRange = Range(contentRange, in: html) else { continue }
            let content = String(html[contentSwiftRange])

            sections.append((title: title, content: content))
        }

        return sections.isEmpty ? [("", html)] : sections
    }

    /// Fallback: extracts sections by identifying <ul> blocks and any preceding text as title
    private func extractSectionsFromLists(_ html: String) -> [(title: String, content: String)] {
        var sections: [(title: String, content: String)] = []

        // Pattern to find <ul>...</ul> blocks
        let ulPattern = "<ul[^>]*>(.*?)</ul>"
        guard let ulRegex = try? NSRegularExpression(pattern: ulPattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else {
            return [("", html)]
        }

        let range = NSRange(location: 0, length: html.utf16.count)
        let ulMatches = ulRegex.matches(in: html, options: [], range: range)

        var lastPosition = 0

        for match in ulMatches {
            // Get text before <ul> as potential title
            let titleRange = NSRange(location: lastPosition, length: match.range.lowerBound - lastPosition)
            var title = ""

            if let titleSwiftRange = Range(titleRange, in: html) {
                let titleText = String(html[titleSwiftRange])
                // Extract last line/paragraph before the list as title
                let titleLines = titleText.components(separatedBy: .newlines)
                    .map { cleanHTMLTags($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                title = titleLines.last ?? ""
            }

            // Extract <ul> content
            guard let contentSwiftRange = Range(match.range, in: html) else { continue }
            let content = String(html[contentSwiftRange])

            sections.append((title: title, content: content))
            lastPosition = match.range.upperBound
        }

        return sections.isEmpty ? [("", html)] : sections
    }
    
    private func extractListItems(from htmlText: String) -> [String] {
        print("🔍 [extractListItems] Input length: \(htmlText.count)")

        // PRIORITY: Extract from HTML <li> tags if present
        let listTagPattern = "<li[^>]*>(.*?)</li>"
        if let regex = try? NSRegularExpression(pattern: listTagPattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) {
            let range = NSRange(location: 0, length: htmlText.utf16.count)
            let matches = regex.matches(in: htmlText, options: [], range: range)

            if !matches.isEmpty {
                print("🔍 [extractListItems] Found \(matches.count) <li> tags")
                // Found <li> tags - extract and return immediately, no fallback
                let items = matches.compactMap { match -> String? in
                    guard match.numberOfRanges > 1 else { return nil }
                    let contentRange = match.range(at: 1)
                    guard let range = Range(contentRange, in: htmlText) else { return nil }
                    let content = String(htmlText[range])
                    let cleaned = cleanHTMLTags(content).trimmingCharacters(in: .whitespacesAndNewlines)
                    return cleaned.isEmpty ? nil : cleaned
                }

                // Return items only if we found valid content
                if !items.isEmpty {
                    print("🔍 [extractListItems] Returning \(items.count) items from <li> tags")
                    return items
                } else {
                    print("🔍 [extractListItems] <li> tags found but all content was empty")
                }
            } else {
                print("🔍 [extractListItems] No <li> tags found, trying fallbacks")
            }
        }

        // Clean HTML tags for fallback processing
        let cleanText = cleanHTMLTags(htmlText)

        // FALLBACK 1: Try splitting by common bullet markers
        let bulletMarkers = ["•", "●", "○", "■", "□", "▪", "▫", "–", "—"]
        for marker in bulletMarkers {
            if cleanText.contains(marker) {
                return cleanText
                    .components(separatedBy: marker)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
            }
        }

        // FALLBACK 2: Try splitting by newlines (multiple lines)
        let lines = cleanText.components(separatedBy: .newlines)
        if lines.count > 1 {
            let nonEmptyLines = lines
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }

            if nonEmptyLines.count > 1 {
                return nonEmptyLines
            }
        }

        // REMOVED: Semicolon splitting - semicolons are part of item text, not delimiters

        // FALLBACK 3: Try splitting by period + space before uppercase letter (sentences)
        // Only use for very long text blocks that look like concatenated sentences
        if cleanText.count > 200 {  // Only for long text blocks
            let sentencePattern = "\\.\\s+(?=[А-ЯA-Z])"
            if let regex = try? NSRegularExpression(pattern: sentencePattern, options: []) {
                let range = NSRange(location: 0, length: cleanText.utf16.count)
                let matches = regex.matches(in: cleanText, options: [], range: range)

                if !matches.isEmpty {
                    var items: [String] = []
                    var lastIndex = cleanText.startIndex

                    for match in matches {
                        if let range = Range(match.range, in: cleanText) {
                            let item = String(cleanText[lastIndex..<range.lowerBound])
                                .trimmingCharacters(in: .whitespacesAndNewlines)
                            if !item.isEmpty {
                                items.append(item + ".")
                            }
                            lastIndex = range.upperBound
                        }
                    }

                    // Add remaining text
                    let lastItem = String(cleanText[lastIndex...])
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if !lastItem.isEmpty {
                        items.append(lastItem)
                    }

                    if items.count > 1 {
                        return items
                    }
                }
            }
        }

        // Last resort: return as single item if text is present
        let trimmed = cleanText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? [] : [trimmed]
    }

    private func extractSkills(_ keySkills: [HHKeySkill]?) -> [String] {
        return keySkills?.map { $0.name } ?? []
    }

    /// Removes <script> and <style> tags from HTML BEFORE parsing structure
    private func removeScriptsAndStyles(_ html: String) -> String {
        var cleanedHTML = html

        // Remove <script> tags and their content
        let scriptPattern = "<script[^>]*>.*?</script>"
        if let scriptRegex = try? NSRegularExpression(pattern: scriptPattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) {
            let range = NSRange(location: 0, length: cleanedHTML.utf16.count)
            cleanedHTML = scriptRegex.stringByReplacingMatches(in: cleanedHTML, options: [], range: range, withTemplate: "")
        }

        // Remove <style> tags and their content
        let stylePattern = "<style[^>]*>.*?</style>"
        if let styleRegex = try? NSRegularExpression(pattern: stylePattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) {
            let range = NSRange(location: 0, length: cleanedHTML.utf16.count)
            cleanedHTML = styleRegex.stringByReplacingMatches(in: cleanedHTML, options: [], range: range, withTemplate: "")
        }

        return cleanedHTML
    }

    private func cleanHTMLTags(_ text: String) -> String {
        // Remove all HTML tags (scripts/styles already removed by removeScriptsAndStyles)
        var cleanedText = text
        let regex = try? NSRegularExpression(pattern: "<[^>]+>", options: .caseInsensitive)
        let range = NSRange(location: 0, length: cleanedText.utf16.count)
        cleanedText = regex?.stringByReplacingMatches(in: cleanedText, options: [], range: range, withTemplate: "") ?? cleanedText

        return cleanedText
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private func cleanHTMLDescription(_ htmlDescription: String) -> String {
        let cleanText = cleanHTMLTags(htmlDescription)
        
        let maxLength = 500
        if cleanText.count > maxLength {
            let truncated = String(cleanText.prefix(maxLength))
            return truncated + "..."
        }
        
        return cleanText
    }
    
    private func formatDate(_ dateString: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        
        if let date = formatter.date(from: dateString) {
            let displayFormatter = DateFormatter()
            displayFormatter.dateStyle = .medium
            displayFormatter.timeStyle = .none
            displayFormatter.locale = Locale(identifier: "ru_RU")
            return displayFormatter.string(from: date)
        }
        
        return dateString
    }
}
