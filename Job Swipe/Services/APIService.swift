//
//  APIService.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import Foundation

final class APIService {
    static let shared = APIService()

    private let oauthService = OAuthService.shared
    private let baseURL = SuperJobConfig.apiBaseURL

    private init() {}

    // MARK: - Job Search

    func loadJobs(page: Int = 0, perPage: Int = 20, searchText: String? = nil) async throws -> JobSearchResponse {
        var effectiveSearchText = searchText
        if (effectiveSearchText == nil || effectiveSearchText?.isEmpty == true),
           let resumeTitle = UserDefaults.standard.string(forKey: "selectedResumeTitle"),
           !resumeTitle.isEmpty {
            effectiveSearchText = resumeTitle
        }

        var queryItems = baseVacancyQueryItems(page: page, perPage: perPage)

        if let searchText = effectiveSearchText, !searchText.isEmpty {
            queryItems.append(URLQueryItem(name: "keyword", value: searchText))
        }

        if let selectedResumeId = UserDefaults.standard.string(forKey: "selectedResumeId"),
           !selectedResumeId.isEmpty {
            queryItems.append(URLQueryItem(name: "id_resume", value: selectedResumeId))
        }

        let response: SuperJobListResponse<SuperJobVacancy> = try await performGETRequest(
            endpoint: "/2.0/vacancies/",
            queryItems: queryItems,
            responseType: SuperJobListResponse<SuperJobVacancy>.self,
            requiresAuthentication: true
        )

        return JobSearchResponse(listResponse: response, page: page, perPage: min(perPage, 100))
    }

    func loadJobsForResume(resumeId: String, page: Int = 0, perPage: Int = 20) async throws -> JobSearchResponse {
        var queryItems = baseVacancyQueryItems(page: page, perPage: perPage)
        queryItems.append(URLQueryItem(name: "id_resume", value: resumeId))

        let response: SuperJobListResponse<SuperJobVacancy> = try await performGETRequest(
            endpoint: "/2.0/vacancies/",
            queryItems: queryItems,
            responseType: SuperJobListResponse<SuperJobVacancy>.self,
            requiresAuthentication: true
        )

        return JobSearchResponse(listResponse: response, page: page, perPage: min(perPage, 100))
    }

    /// Generic vacancy search supporting flexible cascade levels.
    /// Pass `townId = nil` to search across all locations.
    func searchVacancies(
        page: Int,
        perPage: Int,
        resumeId: String? = nil,
        keyword: String? = nil,
        townId: String? = SuperJobConfig.defaultTownId,
        catalogues: [String] = [],
        filters: SearchFilters = SearchFilters()
    ) async throws -> JobSearchResponse {
        var queryItems: [URLQueryItem] = [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "count", value: String(min(perPage, 100))),
            URLQueryItem(name: "order_field", value: "date"),
            URLQueryItem(name: "order_direction", value: "desc")
        ]
        if let townId, !townId.isEmpty {
            queryItems.append(URLQueryItem(name: "town", value: townId))
        }
        if let resumeId, !resumeId.isEmpty {
            queryItems.append(URLQueryItem(name: "id_resume", value: resumeId))
        }
        // filters.keyword overrides cascade keyword when set
        let effectiveKeyword = filters.keyword.isEmpty ? keyword : filters.keyword
        if let kw = effectiveKeyword, !kw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            queryItems.append(URLQueryItem(name: "keyword", value: kw))
        }
        for catalogueId in catalogues where !catalogueId.isEmpty {
            queryItems.append(URLQueryItem(name: "catalogues", value: catalogueId))
        }
        // filter-specific API params
        if let salary = Int(filters.salaryFrom), salary > 0 {
            queryItems.append(URLQueryItem(name: "payment_from", value: String(salary)))
        }
        if filters.hideSalaryless {
            queryItems.append(URLQueryItem(name: "no_agreement", value: "1"))
        }
        for id in filters.employmentTypes.sorted() {
            queryItems.append(URLQueryItem(name: "type_of_work", value: String(id)))
        }
        for id in filters.workFormats.sorted() {
            queryItems.append(URLQueryItem(name: "place_of_work", value: String(id)))
        }
        if !filters.companyName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            queryItems.append(URLQueryItem(name: "firm_name", value: filters.companyName))
        }
        for code in filters.drivingLicenses.sorted() {
            queryItems.append(URLQueryItem(name: "drive", value: code))
        }
        if !filters.foreignLanguage.isEmpty {
            queryItems.append(URLQueryItem(name: "language", value: filters.foreignLanguage))
        }

        let response: SuperJobListResponse<SuperJobVacancy> = try await performGETRequest(
            endpoint: "/2.0/vacancies/",
            queryItems: queryItems,
            responseType: SuperJobListResponse<SuperJobVacancy>.self,
            requiresAuthentication: true
        )

        return JobSearchResponse(listResponse: response, page: page, perPage: min(perPage, 100))
    }

    func getJobDetails(id: String) async throws -> JobDetail {
        try await performGETRequest(
            endpoint: "/2.0/vacancies/\(id)/",
            queryItems: [],
            responseType: JobDetail.self,
            requiresAuthentication: true
        )
    }

    // MARK: - Applications

    func loadApplications(page: Int = 0, perPage: Int = 20) async throws -> ApplicationsResponse {
        let queryItems = [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "count", value: String(min(perPage, 100)))
        ]

        let history: SuperJobListResponse<SuperJobApplication> = try await performGETRequest(
            endpoint: "/2.0/messages/history/all/",
            queryItems: queryItems,
            responseType: SuperJobListResponse<SuperJobApplication>.self,
            requiresAuthentication: true
        )

        let responseMarkers: [SuperJobApplication]
        do {
            let messages: SuperJobListResponse<SuperJobApplication> = try await performGETRequest(
                endpoint: "/2.0/messages/",
                queryItems: queryItems,
                responseType: SuperJobListResponse<SuperJobApplication>.self,
                requiresAuthentication: true
            )
            responseMarkers = messages.objects
        } catch {
            print("⚠️ Could not load SuperJob employer responses: \(error)")
            responseMarkers = []
        }

        let responseVacancyIds = Set(responseMarkers.compactMap(\.vacancyId).map(String.init))
        let responseResumeIds = Set(responseMarkers.compactMap(\.resumeId).map(String.init))
        let mergedItems = history.objects.map { item in
            let hasResponse = item.hasUpdates ||
                item.statusIndicatesResponse ||
                item.vacancyId.map { responseVacancyIds.contains(String($0)) } == true ||
                item.resumeId.map { responseResumeIds.contains(String($0)) } == true

            return item.marked(hasResponse: hasResponse)
        }

        return ApplicationsResponse(
            items: mergedItems,
            found: history.total,
            pages: history.more ? page + 2 : page + 1,
            page: page,
            perPage: min(perPage, 100)
        )
    }

    @discardableResult
    func applyToJob(vacancyId: String, message: String? = nil) async throws -> SuperJobApplyResponse {
        guard let selectedResumeId = UserDefaults.standard.string(forKey: "selectedResumeId"),
              !selectedResumeId.isEmpty else {
            throw APIError.resumeRequired
        }

        var parameters = [
            "id_cv": selectedResumeId,
            "id_vacancy": vacancyId
        ]

        if let message, !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            parameters["comment"] = message
        }

        do {
            return try await performPOSTFormRequest(
                endpoint: "/2.0/send_cv_on_vacancy/",
                parameters: parameters,
                responseType: SuperJobApplyResponse.self,
                requiresAuthentication: true
            )
        } catch APIError.apiMessage(let message) where Self.indicatesExternalApplication(message) {
            throw APIError.requiresExternalApplication(url: Self.extractURL(from: message))
        }
    }

    /// SuperJob sometimes refuses /send_cv_on_vacancy/ for vacancies where the
    /// employer accepts responses only via a custom external form. The signal
    /// arrives only as a free-form Russian error message — detect it heuristically.
    private static func indicatesExternalApplication(_ message: String) -> Bool {
        let lower = message.lowercased()
        let markers = [
            "анкет",          // "...заполнить анкету..."
            "на сайте",       // "...на сайте работодателя..."
            "на её сайте",
            "на ее сайте",
            "external",
            "внешн"
        ]
        return markers.contains { lower.contains($0) }
    }

    private static func extractURL(from text: String) -> String? {
        let pattern = "https?://[A-Za-z0-9./?=_%&:#@~+\\-]+"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(location: 0, length: text.utf16.count)
        guard let match = regex.firstMatch(in: text, range: range),
              let swiftRange = Range(match.range, in: text) else { return nil }
        return String(text[swiftRange])
    }

    // MARK: - Resumes

    func loadResumes(page: Int = 0, perPage: Int = 20) async throws -> ResumeListResponse {
        let queryItems = [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "count", value: String(min(perPage, 100)))
        ]

        let response: SuperJobListResponse<Resume> = try await performGETRequest(
            endpoint: "/2.0/user_cvs/",
            queryItems: queryItems,
            responseType: SuperJobListResponse<Resume>.self,
            requiresAuthentication: true
        )

        return ResumeListResponse(listResponse: response, page: page, perPage: min(perPage, 100))
    }

    func getResumeDetails(id: String) async throws -> Resume {
        try await performGETRequest(
            endpoint: "/2.0/resumes/\(id)/",
            queryItems: [],
            responseType: Resume.self,
            requiresAuthentication: true
        )
    }

    func getUserProfile() async throws -> UserProfile {
        try await performGETRequest(
            endpoint: "/2.0/user/current/",
            queryItems: [],
            responseType: UserProfile.self,
            requiresAuthentication: true
        )
    }

    // MARK: - Resume Wizard Compatibility

    func getProfessionalRoles() async throws -> [ProfessionalRoleItem] {
        []
    }

    func getAreas() async throws -> [AreaItem] {
        []
    }

    func getDictionaries() async throws -> DictionariesResponse {
        DictionariesResponse(educationLevel: nil, gender: nil, citizenship: nil, workTicket: nil)
    }

    func getCitizenships() async throws -> [CitizenshipItem] {
        let response: SuperJobListResponse<SuperJobNamedItem> = try await performGETRequest(
            endpoint: "/2.0/countries/",
            queryItems: [],
            responseType: SuperJobListResponse<SuperJobNamedItem>.self,
            requiresAuthentication: false
        )

        return response.objects.map { CitizenshipItem(id: $0.id, name: $0.title) }
    }

    func getSkillSuggestions(text: String) async throws -> [SkillSuggestion] {
        []
    }

    func getPositionSuggestions(text: String) async throws -> [SkillSuggestion] {
        []
    }

    func getEducationalInstitutionSuggestions(text: String) async throws -> [EducationalInstitutionSuggestion] {
        let response: SuperJobListResponse<SuperJobNamedItem> = try await performGETRequest(
            endpoint: "/2.0/institutes/",
            queryItems: [URLQueryItem(name: "keyword", value: text)],
            responseType: SuperJobListResponse<SuperJobNamedItem>.self,
            requiresAuthentication: false
        )

        return response.objects.map { EducationalInstitutionSuggestion(id: $0.id, text: $0.title, acronym: nil) }
    }

    func getFacultySuggestions(text: String) async throws -> [FacultySuggestion] {
        []
    }

    func getFieldOfStudySuggestions(text: String, institutionId: String? = nil) async throws -> [SpecializationSuggestion] {
        []
    }

    func createResume(data: [String: Any]) async throws -> CreateResumeResponse {
        throw APIError.unsupportedFeature("Создание резюме временно доступно только на сайте SuperJob.")
    }

    func updateResume(resumeId: String, data: [String: Any]) async throws {
        throw APIError.unsupportedFeature("Редактирование резюме временно доступно только на сайте SuperJob.")
    }

    func publishResume(resumeId: String) async throws {
        throw APIError.unsupportedFeature("Публикация резюме временно доступна только на сайте SuperJob.")
    }

    func getResumeConditions() async throws -> ResumeConditionsResponse {
        ResumeConditionsResponse(readyToPublish: false, canPublish: false, fields: nil, requiredFields: nil)
    }

    func getResumeConditions(resumeId: String) async throws -> ResumeConditionsResponse {
        ResumeConditionsResponse(readyToPublish: false, canPublish: false, fields: nil, requiredFields: nil)
    }

    func loadEducationFromResumes() async throws -> [EducationFromProfile] {
        []
    }

    // MARK: - Request Helpers

    private func baseVacancyQueryItems(page: Int, perPage: Int) -> [URLQueryItem] {
        [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "count", value: String(min(perPage, 100))),
            URLQueryItem(name: "town", value: SuperJobConfig.defaultTownId),
            URLQueryItem(name: "order_field", value: "date"),
            URLQueryItem(name: "order_direction", value: "desc")
        ]
    }

    private func performGETRequest<T: Decodable>(
        endpoint: String,
        queryItems: [URLQueryItem],
        responseType: T.Type,
        requiresAuthentication: Bool,
        retryCount: Int = 0
    ) async throws -> T {
        guard let secretKey = SuperJobConfig.secretKey else {
            throw APIError.configurationMissing("SUPERJOB_SECRET_KEY")
        }

        guard var urlComponents = URLComponents(string: baseURL + endpoint) else {
            throw APIError.invalidURL
        }

        if !queryItems.isEmpty {
            urlComponents.queryItems = queryItems
        }

        guard let url = urlComponents.url else {
            throw APIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(secretKey, forHTTPHeaderField: "X-Api-App-Id")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("JobSwipe/1.0", forHTTPHeaderField: "User-Agent")

        if requiresAuthentication {
            do {
                request.setValue("Bearer \(try await oauthService.ensureValidToken())", forHTTPHeaderField: "Authorization")
            } catch {
                throw APIError.authenticationRequired
            }
        }

        return try await performRequest(
            request,
            responseType: responseType,
            requiresAuthentication: requiresAuthentication,
            retryCount: retryCount
        ) {
            try await performGETRequest(
                endpoint: endpoint,
                queryItems: queryItems,
                responseType: responseType,
                requiresAuthentication: requiresAuthentication,
                retryCount: retryCount + 1
            )
        }
    }

    private func performPOSTFormRequest<T: Decodable>(
        endpoint: String,
        parameters: [String: String],
        responseType: T.Type,
        requiresAuthentication: Bool,
        retryCount: Int = 0
    ) async throws -> T {
        guard let secretKey = SuperJobConfig.secretKey else {
            throw APIError.configurationMissing("SUPERJOB_SECRET_KEY")
        }

        guard let url = URL(string: baseURL + endpoint) else {
            throw APIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(secretKey, forHTTPHeaderField: "X-Api-App-Id")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("JobSwipe/1.0", forHTTPHeaderField: "User-Agent")
        request.httpBody = formURLEncodedData(parameters)

        if requiresAuthentication {
            do {
                request.setValue("Bearer \(try await oauthService.ensureValidToken())", forHTTPHeaderField: "Authorization")
            } catch {
                throw APIError.authenticationRequired
            }
        }

        return try await performRequest(
            request,
            responseType: responseType,
            requiresAuthentication: requiresAuthentication,
            retryCount: retryCount
        ) {
            try await performPOSTFormRequest(
                endpoint: endpoint,
                parameters: parameters,
                responseType: responseType,
                requiresAuthentication: requiresAuthentication,
                retryCount: retryCount + 1
            )
        }
    }

    private func performRequest<T: Decodable>(
        _ request: URLRequest,
        responseType: T.Type,
        requiresAuthentication: Bool,
        retryCount: Int,
        retry: () async throws -> T
    ) async throws -> T {
        print("➡️ REQUEST: \(request.httpMethod ?? "GET") \(request.url?.absoluteString ?? "")")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIError.networkError(error)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        print("⬅️ RESPONSE: \(httpResponse.statusCode)")

        switch httpResponse.statusCode {
        case 200...299:
            if data.isEmpty {
                if responseType == EmptyResponse.self {
                    return EmptyResponse() as! T
                }
                throw APIError.invalidResponse
            }

            do {
                return try JSONDecoder.superJob.decode(responseType, from: data)
            } catch {
                if let responseString = String(data: data, encoding: .utf8) {
                    print("❌ DECODING ERROR: \(error)")
                    print("📄 Full response for debugging:\n\(responseString)")
                }
                throw APIError.decodingFailed(error)
            }

        case 401, 410:
            if requiresAuthentication && retryCount < 1 {
                print("🔄 SuperJob token rejected/expired, refreshing and retrying...")
                do {
                    try await oauthService.refreshStoredToken()
                } catch {
                    throw APIError.authenticationFailed
                }
                return try await retry()
            }
            throw APIError.authenticationFailed

        case 403:
            throw decodeServerError(from: data) ?? APIError.forbidden

        case 404:
            throw APIError.notFound

        case 429, 503:
            throw APIError.rateLimitExceeded

        case 500...599:
            throw APIError.serverError(httpResponse.statusCode)

        default:
            throw decodeServerError(from: data) ?? APIError.httpError(httpResponse.statusCode)
        }
    }

    private func decodeServerError(from data: Data) -> APIError? {
        guard let errorResponse = try? JSONDecoder().decode(SuperJobErrorResponse.self, from: data) else {
            return nil
        }

        return APIError.apiMessage(errorResponse.error.message)
    }

    private func formURLEncodedData(_ parameters: [String: String]) -> Data? {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

        let body = parameters
            .sorted { $0.key < $1.key }
            .map { key, value in
                let encodedKey = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
                let encodedValue = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
                return "\(encodedKey)=\(encodedValue)"
            }
            .joined(separator: "&")

        return body.data(using: .utf8)
    }
}

// MARK: - Shared Decoding

extension JSONDecoder {
    static let superJob: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }()
}

// MARK: - API Errors

enum APIError: LocalizedError {
    case fileNotFound
    case decodingFailed(Error)
    case networkError(Error)
    case invalidURL
    case invalidResponse
    case authenticationRequired
    case authenticationFailed
    case forbidden
    case notFound
    case rateLimitExceeded
    case serverError(Int)
    case httpError(Int)
    case configurationMissing(String)
    case resumeRequired
    case unsupportedFeature(String)
    case apiMessage(String)
    case requiresExternalApplication(url: String?)

    var errorDescription: String? {
        switch self {
        case .fileNotFound:
            return "Jobs file not found in app bundle"
        case .decodingFailed(let error):
            return "Failed to decode response data: \(error.localizedDescription)"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .invalidURL:
            return "Invalid API URL"
        case .invalidResponse:
            return "Invalid response from server"
        case .authenticationRequired:
            return "Authentication required. Please log in."
        case .authenticationFailed:
            return "Authentication failed. Please log in again."
        case .forbidden:
            return "Access forbidden"
        case .notFound:
            return "Resource not found"
        case .rateLimitExceeded:
            return "Rate limit exceeded. Please try again later."
        case .serverError(let code):
            return "Server error: \(code)"
        case .httpError(let code):
            return "HTTP error: \(code)"
        case .configurationMissing(let key):
            return "Missing \(key). Add it to the app configuration before using SuperJob."
        case .resumeRequired:
            return "Выберите резюме SuperJob в профиле, чтобы отправлять отклики."
        case .unsupportedFeature(let message):
            return message
        case .apiMessage(let message):
            return message
        case .requiresExternalApplication:
            return "Эта вакансия принимает отклики только через анкету на сайте работодателя."
        }
    }
}

private struct EmptyResponse: Decodable {
    init() {}
}

struct SuperJobErrorResponse: Decodable, Equatable {
    let error: SuperJobError
}

struct SuperJobError: Decodable, Equatable {
    let code: Int?
    let message: String
}

// MARK: - User Profile

struct UserProfile: Decodable {
    let id: String?
    let firstName: String?
    let lastName: String?
    let middleName: String?
    let email: String?
    let phone: String?
    let isApplicant: Bool?
    let isEmployer: Bool?

    enum CodingKeys: String, CodingKey {
        case id
        case email
        case name
        case phoneNumber = "phone_number"
        case isEmployer = "hr"
    }

    private let name: String?
    private let phoneNumber: String?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeFlexibleStringIfPresent(forKey: .id)
        email = try container.decodeIfPresent(String.self, forKey: .email)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        phoneNumber = try container.decodeIfPresent(String.self, forKey: .phoneNumber)
        isEmployer = try container.decodeIfPresent(Bool.self, forKey: .isEmployer)
        isApplicant = !(isEmployer ?? false)

        let parts = (name ?? "").split(separator: " ").map(String.init)
        lastName = parts.count > 1 ? parts.first : nil
        firstName = parts.count > 1 ? parts.dropFirst().first : parts.first
        middleName = parts.count > 2 ? parts.dropFirst(2).joined(separator: " ") : nil
        phone = phoneNumber
    }

}

// MARK: - Resume Conditions Compatibility

struct ResumeConditionsResponse: Codable {
    let readyToPublish: Bool?
    let canPublish: Bool?
    let fields: [String: FieldCondition]?
    let requiredFields: [String]?

    enum CodingKeys: String, CodingKey {
        case readyToPublish = "ready_to_publish"
        case canPublish = "can_publish"
        case fields
        case requiredFields = "required_fields"
    }

    func incompleteRequiredFields() -> [String] {
        guard let fields else { return [] }

        return fields.compactMap { key, condition in
            if (condition.required ?? false) && !(condition.completed ?? false) {
                return key
            }
            return nil
        }
    }

    var isReadyToPublish: Bool {
        if let readyToPublish { return readyToPublish }
        if let canPublish { return canPublish }
        return incompleteRequiredFields().isEmpty
    }
}

struct FieldCondition: Codable {
    let required: Bool?
    let completed: Bool?
    let minLength: Int?
    let maxLength: Int?
    let minCount: Int?
    let maxCount: Int?

    enum CodingKeys: String, CodingKey {
        case required
        case completed
        case minLength = "min_length"
        case maxLength = "max_length"
        case minCount = "min_count"
        case maxCount = "max_count"
    }
}

struct EducationFromProfile: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let nameId: String?
    let organization: String?
    let organizationId: String?
    let result: String?
    let resultId: String?
    let year: Int?
    let faculty: String?
    let form: String?
    let educationLevel: EducationLevelItem?

    init(
        id: String,
        name: String,
        nameId: String? = nil,
        organization: String? = nil,
        organizationId: String? = nil,
        result: String? = nil,
        resultId: String? = nil,
        year: Int? = nil,
        faculty: String? = nil,
        form: String? = nil,
        educationLevel: EducationLevelItem? = nil
    ) {
        self.id = id
        self.name = name
        self.nameId = nameId
        self.organization = organization
        self.organizationId = organizationId
        self.result = result
        self.resultId = resultId
        self.year = year
        self.faculty = faculty
        self.form = form
        self.educationLevel = educationLevel
    }

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case nameId = "name_id"
        case organization
        case organizationId = "organization_id"
        case result
        case resultId = "result_id"
        case year
        case faculty
        case form
        case educationLevel
    }
}
