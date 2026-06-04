import Foundation

struct Application: Codable, Identifiable, Equatable {
    let id: String
    let jobTitle: String
    let company: String
    let appliedAt: Date
    let status: ApplicationStatus
    let jobId: String
    let url: String?
    let companyLogoUrl: String?
    let salary: String?
    let location: String?
    let hasResponse: Bool

    enum CodingKeys: String, CodingKey {
        case id, status, url
        case jobTitle = "job_title"
        case company = "employer_name"
        case appliedAt = "created_at"
        case jobId = "vacancy_id"
        case companyLogoUrl = "employer_logo_url"
        case salary, location
        case hasResponse = "has_updates"
    }
}

enum ApplicationStatus: String, Codable, CaseIterable {
    case sent = "submitted"
    case viewed = "viewed"
    case invited = "invitation"
    case rejected = "discard"
    case response = "response"

    var displayName: String {
        switch self {
        case .sent:
            return "Отправлено"
        case .viewed:
            return "Просмотрено"
        case .invited:
            return "Приглашение"
        case .rejected:
            return "Отказ"
        case .response:
            return "Ответ"
        }
    }

    var color: String {
        switch self {
        case .sent:
            return "blue"
        case .viewed:
            return "orange"
        case .invited:
            return "green"
        case .rejected:
            return "red"
        case .response:
            return "purple"
        }
    }

    static func fromSuperJob(status: Int?, statusText: String?, hasResponse: Bool) -> ApplicationStatus {
        // 🐞 Bug fix: classify the concrete outcome (отказ / приглашение) BEFORE
        // falling back to the generic `.response`. Previously `hasResponse`
        // short-circuited to `.response`, so a rejection that also carried an
        // update (hasUpdates) was mislabeled "Ответ" instead of "Отказ".
        let normalizedText = (statusText ?? "").lowercased()
        if normalizedText.contains("отклон") ||
            normalizedText.contains("отказ") ||
            normalizedText.contains("refus") ||
            normalizedText.contains("reject") {
            return .rejected
        }
        if normalizedText.contains("приглаш") || normalizedText.contains("invited") {
            return .invited
        }
        if normalizedText.contains("просмотр") || normalizedText.contains("view") {
            return .viewed
        }

        switch status {
        case 2, 30:
            return .rejected
        default:
            break
        }

        return hasResponse ? .response : .sent
    }
}

struct ApplicationsResponse: Decodable {
    let items: [SuperJobApplication]
    let found: Int
    let pages: Int
    let page: Int
    let perPage: Int

    enum CodingKeys: String, CodingKey {
        case items, found, pages, page
        case perPage = "per_page"
    }

    init(items: [SuperJobApplication], found: Int, pages: Int, page: Int, perPage: Int) {
        self.items = items
        self.found = found
        self.pages = pages
        self.page = page
        self.perPage = perPage
    }
}

struct SuperJobApplication: Decodable, Equatable {
    let id: String
    let vacancyId: Int?
    let resumeId: Int?
    let firmName: String?
    let contactFace: String?
    let dateSent: Int?
    let positionName: String?
    let title: String?
    let body: String?
    let archive: Bool?
    let storage: Bool?
    let resumeAdditionalInfo: String?
    let statusText: String?
    let status: Int?
    let vacancy: SuperJobVacancy?
    let message: Bool?
    var hasUpdates: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case key
        case vacancyId = "id_vacancy"
        case resumeId = "id_resume"
        case firmName = "firm_name"
        case contactFace = "contact_face"
        case dateSent = "date_sent"
        case positionName = "position_name"
        case title
        case body
        case archive
        case storage
        case resumeAdditionalInfo = "resume_additional_info"
        case statusText = "status_text"
        case status
        case vacancy
        case message
        case new
    }

    init(
        id: String,
        vacancyId: Int?,
        resumeId: Int?,
        firmName: String?,
        contactFace: String?,
        dateSent: Int?,
        positionName: String?,
        title: String?,
        body: String?,
        archive: Bool?,
        storage: Bool?,
        resumeAdditionalInfo: String?,
        statusText: String?,
        status: Int?,
        vacancy: SuperJobVacancy?,
        message: Bool?,
        hasUpdates: Bool
    ) {
        self.id = id
        self.vacancyId = vacancyId
        self.resumeId = resumeId
        self.firmName = firmName
        self.contactFace = contactFace
        self.dateSent = dateSent
        self.positionName = positionName
        self.title = title
        self.body = body
        self.archive = archive
        self.storage = storage
        self.resumeAdditionalInfo = resumeAdditionalInfo
        self.statusText = statusText
        self.status = status
        self.vacancy = vacancy
        self.message = message
        self.hasUpdates = hasUpdates
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedId = (try? container.decodeFlexibleStringIfPresent(forKey: .id)) ??
            (try? container.decodeFlexibleStringIfPresent(forKey: .key))

        vacancyId = try container.decodeFlexibleIntIfPresent(forKey: .vacancyId)
        resumeId = try container.decodeFlexibleIntIfPresent(forKey: .resumeId)
        firmName = try? container.decodeIfPresent(String.self, forKey: .firmName)
        contactFace = try? container.decodeIfPresent(String.self, forKey: .contactFace)
        dateSent = try container.decodeFlexibleIntIfPresent(forKey: .dateSent)
        positionName = try? container.decodeIfPresent(String.self, forKey: .positionName)
        title = try? container.decodeIfPresent(String.self, forKey: .title)
        body = try? container.decodeIfPresent(String.self, forKey: .body)
        archive = try? container.decodeIfPresent(Bool.self, forKey: .archive)
        storage = try? container.decodeIfPresent(Bool.self, forKey: .storage)
        resumeAdditionalInfo = try? container.decodeIfPresent(String.self, forKey: .resumeAdditionalInfo)
        let decodedStatusText = try? container.decodeIfPresent(String.self, forKey: .statusText)
        let decodedStatusString = try? container.decodeIfPresent(String.self, forKey: .status)
        statusText = decodedStatusText ?? decodedStatusString
        status = try container.decodeFlexibleIntIfPresent(forKey: .status)
        vacancy = try? container.decodeIfPresent(SuperJobVacancy.self, forKey: .vacancy)
        message = try container.decodeFlexibleBoolIfPresent(forKey: .message)
        hasUpdates = (try container.decodeFlexibleBoolIfPresent(forKey: .new)) ?? false

        let composite = [resumeId.map(String.init), vacancyId.map(String.init), dateSent.map(String.init)]
            .compactMap { $0 }
            .joined(separator: "-")
        // 🐞 Bug fix: fall back to a UUID instead of an empty string. An empty
        // identifier breaks Identifiable usage (SwiftUI ForEach, dict keys) and
        // collides across distinct items.
        id = decodedId ?? (composite.isEmpty ? UUID().uuidString : composite)
    }

    var statusIndicatesResponse: Bool {
        if message == true { return true }
        let normalizedText = (statusText ?? "").lowercased()
        return normalizedText.contains("приглаш") ||
            normalizedText.contains("отклон") ||
            normalizedText.contains("invited") ||
            normalizedText.contains("refused")
    }

    func marked(hasResponse: Bool) -> SuperJobApplication {
        var copy = self
        copy.hasUpdates = hasResponse
        return copy
    }
}
