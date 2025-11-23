//
//  APIService.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import Foundation

class APIService {
    static let shared = APIService()
    
    private let oauthService = OAuthService.shared
    private let baseURL = "https://api.hh.ru"
    
    private init() {}
    
    // MARK: - Job Search
    
    /// Fetches jobs from HH.ru API with authentication
    func loadJobs(page: Int = 0, perPage: Int = 20, searchText: String? = nil) async throws -> JobSearchResponse {
        let endpoint = "/vacancies"
        
        var queryItems = [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "per_page", value: String(min(perPage, 100))), // HH.ru max is 100
            URLQueryItem(name: "area", value: "1"), // Moscow area, can be made configurable
            URLQueryItem(name: "order_by", value: "relevance")
        ]
        
        // If caller didn't provide explicit search text, fall back to selected resume title for better matching
        var effectiveSearchText = searchText
        if (effectiveSearchText == nil || effectiveSearchText?.isEmpty == true),
           let resumeTitle = UserDefaults.standard.string(forKey: "selectedResumeTitle"),
           !resumeTitle.isEmpty {
            effectiveSearchText = resumeTitle
        }
        
        if let searchText = effectiveSearchText, !searchText.isEmpty {
            queryItems.append(URLQueryItem(name: "text", value: searchText))
        }
        
        // Apply active resume filter if selected by user
        if let selectedResumeId = UserDefaults.standard.string(forKey: "selectedResumeId"),
           !selectedResumeId.isEmpty {
            queryItems.append(URLQueryItem(name: "resume", value: selectedResumeId))
        }
        
        return try await performAuthenticatedRequest(
            endpoint: endpoint,
            queryItems: queryItems,
            responseType: JobSearchResponse.self
        )
    }
    
    /// Fetch vacancies recommended for a particular resume (approximates HH card recommendations)
    func loadJobsForResume(resumeId: String, page: Int = 0, perPage: Int = 20) async throws -> JobSearchResponse {
        // Get resume details to extract area/experience/title
        let resume = try await getResumeDetails(id: resumeId)
        
        // Build base items used in all queries
        let base: [URLQueryItem] = [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "per_page", value: String(min(perPage, 100))),
            URLQueryItem(name: "order_by", value: "relevance")
        ]
        
        // Preferred filters extracted from resume
        var roleOrSpec: [URLQueryItem] = []
        if let roles = resume.professionalRoles, !roles.isEmpty {
            roles.forEach { role in
                roleOrSpec.append(URLQueryItem(name: "professional_role", value: role.id))
            }
        } else if let specs = resume.specializations, !specs.isEmpty {
            specs.forEach { spec in
                roleOrSpec.append(URLQueryItem(name: "specialization", value: spec.id))
            }
        }
        
        var areaItems: [URLQueryItem] = []
        if let areaId = resume.area?.id {
            areaItems.append(URLQueryItem(name: "area", value: String(areaId)))
        }
        
        var expItems: [URLQueryItem] = []
        if let expId = resume.experience?.id {
            expItems.append(URLQueryItem(name: "experience", value: expId))
        }
        
        let resumeItem = [URLQueryItem(name: "resume", value: resumeId)]
        let textItem = resume.title.isEmpty ? [] : [URLQueryItem(name: "text", value: resume.title)]
        
        // Construct fallback tiers (from strict → relaxed)
        let tiers: [[URLQueryItem]] = [
            // 1) Role/Spec + Area + Experience + Resume (no text)
            base + roleOrSpec + areaItems + expItems + resumeItem,
            // 2) Role/Spec + Area + Experience (drop resume)
            base + roleOrSpec + areaItems + expItems,
            // 3) Role/Spec + Area (drop experience)
            base + roleOrSpec + areaItems,
            // 4) Role/Spec only
            base + roleOrSpec,
            // 5) Text + Area + Experience
            base + textItem + areaItems + expItems,
            // 6) Text only
            base + textItem,
            // 7) Area + Experience only (very broad)
            base + areaItems + expItems
        ]
        
        // Try each tier until we get a non-empty result
        var lastResponse: JobSearchResponse? = nil
        for (index, items) in tiers.enumerated() {
            do {
                let response: JobSearchResponse = try await performAuthenticatedRequest(
                    endpoint: "/vacancies",
                    queryItems: items,
                    responseType: JobSearchResponse.self
                )
                lastResponse = response
                if response.found > 0 || !response.items.isEmpty {
                    print("✅ Found jobs at fallback tier #\(index + 1) with \(response.items.count) items (found=\(response.found))")
                    return response
                } else {
                    print("ℹ️ No results at tier #\(index + 1), trying next...")
                }
            } catch {
                // If a tier fails (e.g., due to invalid combo), log and continue to next
                print("❌ Error at tier #\(index + 1): \(error)")
            }
        }
        
        // If all tiers failed or returned empty, return the last response or an empty placeholder
        if let last = lastResponse {
            return last
        } else {
            return JobSearchResponse(items: [], found: 0, pages: 0, page: page, perPage: min(perPage, 100))
        }
    }
    
    /// Fetches detailed job information by ID
    func getJobDetails(id: String) async throws -> JobDetail {
        let endpoint = "/vacancies/\(id)"

        return try await performAuthenticatedRequest(
            endpoint: endpoint,
            queryItems: [],
            responseType: JobDetail.self
        )
    }

    // MARK: - Applications (Negotiations)
    
    /// Fetches user's job applications from HH.ru API
    func loadApplications(page: Int = 0, perPage: Int = 20) async throws -> ApplicationsResponse {
        let endpoint = "/negotiations"
        
        let queryItems = [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "per_page", value: String(min(perPage, 100)))
        ]
        
        return try await performAuthenticatedRequest(
            endpoint: endpoint,
            queryItems: queryItems,
            responseType: ApplicationsResponse.self
        )
    }
    
    /// Apply to a job vacancy
    func applyToJob(vacancyId: String, message: String? = nil) async throws -> HHApplication {
        let endpoint = "/negotiations"
        
        // Build request body
        var requestBody: [String: Any] = [
            "vacancy_id": vacancyId
        ]
        
        if let message = message, !message.isEmpty {
            requestBody["message"] = message
        }
        
        return try await performPOSTRequest(
            endpoint: endpoint,
            body: requestBody,
            responseType: HHApplication.self
        )
    }
    
    // MARK: - Resumes
    
    /// Fetches user's resumes from HH.ru API
    func loadResumes(page: Int = 0, perPage: Int = 20) async throws -> ResumeListResponse {
        let endpoint = "/resumes/mine"
        
        let queryItems = [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "per_page", value: String(min(perPage, 100)))
        ]
        
        print("🔍 Loading resumes from HH.ru API...")
        
        do {
            let response: ResumeListResponse = try await performAuthenticatedRequest(
                endpoint: endpoint,
                queryItems: queryItems,
                responseType: ResumeListResponse.self
            )
            print("✅ Successfully parsed resume response with \(response.items.count) items")
            return response
        } catch {
            print("❌ Error in loadResumes: \(error)")
            
            // Try to get raw response for debugging
            do {
                let rawData = try await performAuthenticatedRequestRaw(
                    endpoint: endpoint,
                    queryItems: queryItems
                )
                
                if let jsonString = String(data: rawData, encoding: .utf8) {
                    print("🔍 Raw API Response:")
                    print(jsonString.prefix(500)) // Show first 500 characters
                    
                    // Try to parse as generic JSON to see structure
                    if let jsonObject = try? JSONSerialization.jsonObject(with: rawData),
                       let prettyData = try? JSONSerialization.data(withJSONObject: jsonObject, options: .prettyPrinted),
                       let prettyString = String(data: prettyData, encoding: .utf8) {
                        print("🔍 Formatted JSON Response:")
                        print(prettyString.prefix(1000)) // Show first 1000 characters
                    }
                }
            } catch {
                print("❌ Could not get raw response: \(error)")
            }
            
            throw error
        }
    }
    
    /// Fetches detailed resume information by ID
    func getResumeDetails(id: String) async throws -> Resume {
        let endpoint = "/resumes/\(id)"
        
        return try await performAuthenticatedRequest(
            endpoint: endpoint,
            queryItems: [],
            responseType: Resume.self
        )
    }

    
    // MARK: - Private Methods
    
    private func performPOSTRequest<T: Codable>(
        endpoint: String,
        body: [String: Any],
        responseType: T.Type,
        retryCount: Int = 0
    ) async throws -> T {
        
        // Build URL
        guard let url = URL(string: baseURL + endpoint) else {
            throw APIError.invalidURL
        }
        
        // Get valid access token
        let accessToken: String
        do {
            accessToken = try await oauthService.ensureValidToken()
        } catch {
            throw APIError.authenticationRequired
        }
        
        // Create request
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("JobSwipe/1.0", forHTTPHeaderField: "User-Agent")
        
        // Set request body
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        } catch {
            throw APIError.decodingFailed(error)
        }
        
        // Perform request
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        
        // Handle HTTP errors
        switch httpResponse.statusCode {
        case 200...299:
            // Success - decode response
            do {
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601
                return try decoder.decode(responseType, from: data)
            } catch {
                throw APIError.decodingFailed(error)
            }
            
        case 401:
            // Unauthorized - token might be expired
            if retryCount < 1 {
                print("🔄 Received 401, attempting to refresh token and retry...")
                return try await performPOSTRequest(
                    endpoint: endpoint,
                    body: body,
                    responseType: responseType,
                    retryCount: retryCount + 1
                )
            } else {
                throw APIError.authenticationFailed
            }
            
        case 403:
            throw APIError.forbidden
            
        case 404:
            throw APIError.notFound
            
        case 429:
            throw APIError.rateLimitExceeded
            
        case 500...599:
            throw APIError.serverError(httpResponse.statusCode)
            
        default:
            throw APIError.httpError(httpResponse.statusCode)
        }
    }
    
    /// Performs an authenticated request and returns raw data for debugging
    private func performAuthenticatedRequestRaw(
        endpoint: String,
        queryItems: [URLQueryItem]
    ) async throws -> Data {
        
        // Build URL
        guard var urlComponents = URLComponents(string: baseURL + endpoint) else {
            throw APIError.invalidURL
        }
        
        urlComponents.queryItems = queryItems
        
        guard let url = urlComponents.url else {
            throw APIError.invalidURL
        }
        
        // Get valid access token
        let accessToken: String
        do {
            accessToken = try await oauthService.ensureValidToken()
        } catch {
            throw APIError.authenticationFailed
        }
        
        // Create request
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Job Swipe iOS/1.0", forHTTPHeaderField: "User-Agent")
        
        // Perform request
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        
        print("🌐 Raw response status: \(httpResponse.statusCode)")
        
        switch httpResponse.statusCode {
        case 200...299:
            return data
        case 401:
            throw APIError.authenticationFailed
        case 403:
            throw APIError.authenticationFailed
        case 429:
            throw APIError.rateLimitExceeded
        default:
            throw APIError.httpError(httpResponse.statusCode)
        }
    }
    
    private func performAuthenticatedRequest<T: Codable>(
        endpoint: String,
        queryItems: [URLQueryItem],
        responseType: T.Type,
        retryCount: Int = 0
    ) async throws -> T {
        
        // Build URL
        guard var urlComponents = URLComponents(string: baseURL + endpoint) else {
            throw APIError.invalidURL
        }
        
        if !queryItems.isEmpty {
            urlComponents.queryItems = queryItems
        }
        
        guard let url = urlComponents.url else {
            throw APIError.invalidURL
        }
        
        // Get valid access token
        let accessToken: String
        do {
            accessToken = try await oauthService.ensureValidToken()
        } catch {
            throw APIError.authenticationRequired
        }
        
        // Create request
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("JobSwipe/1.0", forHTTPHeaderField: "User-Agent")
        
        // Perform request
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        
        // Handle HTTP errors
        switch httpResponse.statusCode {
        case 200...299:
            // Success - decode response
            do {
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601
                return try decoder.decode(responseType, from: data)
            } catch {
                throw APIError.decodingFailed(error)
            }
            
        case 401:
            // Unauthorized - token might be expired
            if retryCount < 1 {
                // Try to refresh token and retry once
                print("🔄 Received 401, attempting to refresh token and retry...")
                return try await performAuthenticatedRequest(
                    endpoint: endpoint,
                    queryItems: queryItems,
                    responseType: responseType,
                    retryCount: retryCount + 1
                )
            } else {
                throw APIError.authenticationFailed
            }
            
        case 403:
            throw APIError.forbidden
            
        case 404:
            throw APIError.notFound
            
        case 429:
            throw APIError.rateLimitExceeded
            
        case 500...599:
            throw APIError.serverError(httpResponse.statusCode)
            
        default:
            throw APIError.httpError(httpResponse.statusCode)
        }
    }
}

// MARK: - Response Models

/// HH.ru API response for job search
struct JobSearchResponse: Codable {
    let items: [HHJob]
    let found: Int
    let pages: Int
    let page: Int
    let perPage: Int
    
    enum CodingKeys: String, CodingKey {
        case items, found, pages, page
        case perPage = "per_page"
    }
}

/// HH.ru job vacancy response model
struct HHJob: Codable {
    let id: String
    let name: String
    let employer: HHEmployer
    let area: HHArea
    let salary: HHSalary?
    let snippet: HHSnippet?
    let publishedAt: String
    let url: String
    let experience: HHExperience?
    let employment: HHEmployment?
    let schedule: HHSchedule?
    let workFormat: [HHWorkFormat]?
    let workScheduleByDays: [HHWorkScheduleByDays]?

    enum CodingKeys: String, CodingKey {
        case id, name, employer, area, salary, snippet, url, experience, employment, schedule
        case publishedAt = "published_at"
        case workFormat = "work_format"
        case workScheduleByDays = "work_schedule_by_days"
    }
}

struct HHSchedule: Codable {
    let id: String
    let name: String
}

struct HHWorkFormat: Codable {
    let id: String
    let name: String
}

struct HHWorkScheduleByDays: Codable {
    let id: String
    let name: String
}

struct HHEmployer: Codable {
    let id: String?  // Made optional to handle cases where API doesn't provide employer ID
    let name: String
    let logoUrls: HHLogoUrls?
    let trusted: Bool?  // Verified employer badge

    enum CodingKeys: String, CodingKey {
        case id, name, trusted
        case logoUrls = "logo_urls"
    }
}

struct HHLogoUrls: Codable {
    let original: String?
    let small: String?
    
    enum CodingKeys: String, CodingKey {
        case original = "original"
        case small = "240"
    }
}

struct HHArea: Codable, Equatable {
    let id: String
    let name: String
    
    enum CodingKeys: String, CodingKey {
        case id
        case name
    }
    
    init(id: String, name: String) {
        self.id = id
        self.name = name
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // id can occasionally be returned as number; normalize to String
        if let stringId = try? container.decode(String.self, forKey: .id) {
            self.id = stringId
        } else if let intId = try? container.decode(Int.self, forKey: .id) {
            self.id = String(intId)
        } else {
            self.id = ""
        }
        self.name = (try? container.decode(String.self, forKey: .name)) ?? ""
    }
}

struct HHSalary: Codable {
    let from: Int?
    let to: Int?
    let currency: String
    let gross: Bool?
}

struct HHSnippet: Codable {
    let requirement: String?
    let responsibility: String?
}

struct HHExperience: Codable, Equatable {
    let id: String
    let name: String
}

struct HHEmployment: Codable {
    let id: String
    let name: String
}

/// Detailed job information
struct JobDetail: Codable {
    let id: String
    let name: String
    let description: String
    let brandedDescription: String?  // Rich HTML description for premium employers
    let employer: HHEmployer
    let area: HHArea
    let salary: HHSalary?
    let experience: HHExperience?
    let employment: HHEmployment?
    let publishedAt: String
    let keySkills: [HHKeySkill]?
    let schedule: HHSchedule?
    let workFormat: [HHWorkFormat]?
    let workScheduleByDays: [HHWorkScheduleByDays]?

    enum CodingKeys: String, CodingKey {
        case id, name, description, employer, area, salary, experience, employment, schedule
        case publishedAt = "published_at"
        case keySkills = "key_skills"
        case brandedDescription = "branded_description"
        case workFormat = "work_format"
        case workScheduleByDays = "work_schedule_by_days"
    }
}

struct HHKeySkill: Codable {
    let name: String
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
        }
    }
} 