import Foundation

// MARK: - Application Model
struct Application: Codable, Identifiable, Equatable {
    let id: String
    let jobTitle: String
    let company: String
    let appliedAt: Date
    let status: ApplicationStatus
    let jobId: String
    let url: String?
    let companyLogoUrl: String?
    
    // Additional useful fields for production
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

// MARK: - Application Status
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
}

// MARK: - API Response Models for Applications
struct ApplicationsResponse: Codable {
    let items: [HHApplication]
    let found: Int
    let pages: Int
    let page: Int
    let perPage: Int
    
    enum CodingKeys: String, CodingKey {
        case items, found, pages, page
        case perPage = "per_page"
    }
}

struct HHApplication: Codable {
    let id: String
    let createdAt: String
    let vacancy: HHVacancyInfo
    let state: HHApplicationState
    let hasUpdates: Bool
    
    enum CodingKeys: String, CodingKey {
        case id, vacancy, state
        case createdAt = "created_at"
        case hasUpdates = "has_updates"
    }
}

struct HHVacancyInfo: Codable {
    let id: String
    let name: String
    let employer: HHApplicationEmployer
    let area: HHArea?
    let salary: HHSalary?
    let url: String
}

struct HHApplicationEmployer: Codable {
    let name: String
    let logoUrls: HHLogoUrls?
    
    enum CodingKeys: String, CodingKey {
        case name
        case logoUrls = "logo_urls"
    }
}

struct HHApplicationState: Codable {
    let id: String
    let name: String
} 