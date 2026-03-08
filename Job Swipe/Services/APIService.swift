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
    /// Uses 8-tier cascade filtering:
    /// - Tier 0 (Priority): HH personalized recommendations via /resumes/{id}/similar_vacancies
    /// - Tiers 1-7: Fallback search via /vacancies with progressively relaxed filters
    func loadJobsForResume(resumeId: String, page: Int = 0, perPage: Int = 20) async throws -> JobSearchResponse {

        // ============================================
        // TIER 0: HH Personalized Recommendations (Priority)
        // Uses dedicated endpoint for applicant recommendations
        // ============================================
        do {
            let tier0QueryItems: [URLQueryItem] = [
                URLQueryItem(name: "page", value: String(page)),
                URLQueryItem(name: "per_page", value: String(min(perPage, 50))) // similar_vacancies max is 50
            ]

            let response: JobSearchResponse = try await performAuthenticatedRequest(
                endpoint: "/resumes/\(resumeId)/similar_vacancies",
                queryItems: tier0QueryItems,
                responseType: JobSearchResponse.self
            )

            if response.found > 0 || !response.items.isEmpty {
                print("✅ Found jobs at Tier #0 (similar_vacancies) with \(response.items.count) items (found=\(response.found))")
                return response
            } else {
                print("ℹ️ No results at Tier #0 (similar_vacancies), falling back to tiers 1-7...")
            }
        } catch {
            // Tier 0 failed (e.g., endpoint not available, auth issue) - continue to fallback tiers
            print("⚠️ Tier #0 (similar_vacancies) failed: \(error). Falling back to tiers 1-7...")
        }

        // ============================================
        // TIERS 1-7: Fallback cascade via /vacancies
        // ============================================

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
        let textItem: [URLQueryItem] = {
            if let title = resume.title, !title.isEmpty {
                return [URLQueryItem(name: "text", value: title)]
            }
            return []
        }()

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

        print("🔍 === SKILL LEVEL RESEARCH ===")
        print("🔍 Fetching resume details for ID: \(id)")
        print("🔍 Looking for skill_set structure in response...")

        let resume = try await performAuthenticatedRequest(
            endpoint: endpoint,
            queryItems: [],
            responseType: Resume.self
        )

        print("🔍 === END RESEARCH ===")
        return resume
    }

    // MARK: - Dictionaries & Suggestions

    /// Fetches professional roles dictionary from HH.ru API
    func getProfessionalRoles() async throws -> [ProfessionalRoleItem] {
        let endpoint = "/professional_roles"

        struct RolesResponse: Codable {
            let categories: [ProfessionalRoleItem]
        }

        let response: RolesResponse = try await performUnauthenticatedRequest(
            endpoint: endpoint,
            queryItems: [],
            responseType: RolesResponse.self
        )

        return response.categories
    }

    /// Fetches areas (cities/regions) dictionary from HH.ru API
    func getAreas() async throws -> [AreaItem] {
        let endpoint = "/areas"

        // Areas endpoint returns array directly
        return try await performUnauthenticatedRequest(
            endpoint: endpoint,
            queryItems: [],
            responseType: [AreaItem].self
        )
    }

    /// Fetches common dictionaries (education levels, citizenship, etc.)
    func getDictionaries() async throws -> DictionariesResponse {
        let endpoint = "/dictionaries"

        return try await performUnauthenticatedRequest(
            endpoint: endpoint,
            queryItems: [],
            responseType: DictionariesResponse.self
        )
    }

    /// Fetches citizenship list (countries) from HH.ru API
    /// Note: Citizenship is NOT in /dictionaries, it's in /areas/countries
    func getCitizenships() async throws -> [CitizenshipItem] {
        let endpoint = "/areas/countries"

        // Areas/countries endpoint returns array of countries directly
        return try await performUnauthenticatedRequest(
            endpoint: endpoint,
            queryItems: [],
            responseType: [CitizenshipItem].self
        )
    }

    /// Fetches skill suggestions based on text input
    func getSkillSuggestions(text: String) async throws -> [SkillSuggestion] {
        let endpoint = "/suggests/skill_set"

        let queryItems = [
            URLQueryItem(name: "text", value: text)
        ]

        struct SuggestResponse: Codable {
            let items: [SkillSuggestion]
        }

        let response: SuggestResponse = try await performUnauthenticatedRequest(
            endpoint: endpoint,
            queryItems: queryItems,
            responseType: SuggestResponse.self
        )

        return response.items
    }

    /// Fetches position (profession) suggestions based on text input
    func getPositionSuggestions(text: String) async throws -> [SkillSuggestion] {
        let endpoint = "/suggests/positions"

        let queryItems = [
            URLQueryItem(name: "text", value: text)
        ]

        struct SuggestResponse: Codable {
            let items: [SkillSuggestion]
        }

        let response: SuggestResponse = try await performUnauthenticatedRequest(
            endpoint: endpoint,
            queryItems: queryItems,
            responseType: SuggestResponse.self
        )

        return response.items
    }

    /// Fetches educational institution (university/college) suggestions based on text input
    func getEducationalInstitutionSuggestions(text: String) async throws -> [EducationalInstitutionSuggestion] {
        let endpoint = "/suggests/educational_institutions"

        let queryItems = [
            URLQueryItem(name: "text", value: text)
        ]

        let response: EducationalInstitutionSuggestionsResponse = try await performUnauthenticatedRequest(
            endpoint: endpoint,
            queryItems: queryItems,
            responseType: EducationalInstitutionSuggestionsResponse.self
        )

        return response.items
    }

    /// Fetches faculty/organization suggestions
    func getFacultySuggestions(text: String) async throws -> [FacultySuggestion] {
        let endpoint = "/suggests/faculties"

        let queryItems = [
            URLQueryItem(name: "text", value: text)
        ]

        let response: FacultySuggestionsResponse = try await performUnauthenticatedRequest(
            endpoint: endpoint,
            queryItems: queryItems,
            responseType: FacultySuggestionsResponse.self
        )

        return response.items
    }

    /// Fetches field of study/specialization suggestions
    func getFieldOfStudySuggestions(text: String, institutionId: String? = nil) async throws -> [SpecializationSuggestion] {
        let endpoint = "/suggests/fields_of_study"

        var queryItems = [
            URLQueryItem(name: "text", value: text)
        ]

        // Optionally filter by institution
        if let institutionId = institutionId {
            queryItems.append(URLQueryItem(name: "educational_institution", value: institutionId))
        }

        let response: SpecializationSuggestionsResponse = try await performUnauthenticatedRequest(
            endpoint: endpoint,
            queryItems: queryItems,
            responseType: SpecializationSuggestionsResponse.self
        )

        return response.items
    }

    /// Fetches user profile information
    func getUserProfile() async throws -> UserProfile {
        let endpoint = "/me"

        return try await performAuthenticatedRequest(
            endpoint: endpoint,
            queryItems: [],
            responseType: UserProfile.self
        )
    }

    // MARK: - Resume Creation

    /// Creates a new resume on HH.ru
    func createResume(data: [String: Any]) async throws -> CreateResumeResponse {
        let endpoint = "/resumes"

        return try await performPOSTRequest(
            endpoint: endpoint,
            body: data,
            responseType: CreateResumeResponse.self
        )
    }

    /// Updates an existing resume on HH.ru
    /// - Parameters:
    ///   - resumeId: ID of the resume to update
    ///   - data: Resume data to update
    func updateResume(resumeId: String, data: [String: Any]) async throws {
        let endpoint = "/resumes/\(resumeId)"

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

        // Serialize JSON body
        guard let jsonData = try? JSONSerialization.data(withJSONObject: data) else {
            throw APIError.invalidResponse
        }

        // Create request
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("JobSwipe/1.0", forHTTPHeaderField: "User-Agent")
        request.httpBody = jsonData

        print("➡️ REQUEST: PUT \(url.absoluteString)")

        // Perform request
        let (data, response) = try await URLSession.shared.data(for: request)

        // Handle response
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        print("⬅️ RESPONSE: \(httpResponse.statusCode)")

        if httpResponse.statusCode == 204 || httpResponse.statusCode == 200 {
            print("✅ Resume updated successfully")
        } else {
            // Log error response body for debugging
            if let errorBody = String(data: data, encoding: .utf8) {
                print("❌ ERROR RESPONSE BODY:")
                if let jsonData = try? JSONSerialization.jsonObject(with: data),
                   let prettyPrinted = try? JSONSerialization.data(withJSONObject: jsonData, options: .prettyPrinted),
                   let prettyString = String(data: prettyPrinted, encoding: .utf8) {
                    print(prettyString)
                } else {
                    print(errorBody)
                }
            }
            throw APIError.httpError(httpResponse.statusCode)
        }
    }

    /// Publishes a resume (makes it visible to employers)
    /// - Parameter resumeId: The ID of the resume to publish
    /// - Returns: Void on success (204 No Content)
    func publishResume(resumeId: String) async throws {
        let endpoint = "/resumes/\(resumeId)/publish"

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
        request.setValue("JobSwipe/1.0", forHTTPHeaderField: "User-Agent")

        print("➡️ REQUEST: POST \(url.absoluteString)")

        // Perform request
        let (_, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        print("⬅️ RESPONSE: \(httpResponse.statusCode)")

        // Handle response
        switch httpResponse.statusCode {
        case 204:
            print("✅ Resume published successfully")
            return

        case 400:
            print("❌ Cannot publish: resume is incorrect")
            throw APIError.httpError(400)

        case 403:
            print("❌ Cannot publish: forbidden")
            throw APIError.forbidden

        case 429:
            print("⚠️ Cannot publish: too many requests (rate limited)")
            throw APIError.rateLimitExceeded

        default:
            print("❌ Unexpected status code: \(httpResponse.statusCode)")
            throw APIError.httpError(httpResponse.statusCode)
        }
    }

    /// Gets resume creation conditions (required fields, etc.)
    func getResumeConditions() async throws -> ResumeConditionsResponse {
        let endpoint = "/resumes/conditions"

        return try await performAuthenticatedRequest(
            endpoint: endpoint,
            queryItems: [],
            responseType: ResumeConditionsResponse.self
        )
    }

    /// Gets conditions for a specific resume (check if ready to publish)
    /// - Parameter resumeId: The ID of the resume to check
    /// - Returns: Resume conditions including ready_to_publish flag and incomplete fields
    func getResumeConditions(resumeId: String) async throws -> ResumeConditionsResponse {
        let endpoint = "/resumes/\(resumeId)/conditions"

        return try await performAuthenticatedRequest(
            endpoint: endpoint,
            queryItems: [],
            responseType: ResumeConditionsResponse.self
        )
    }

    /// Loads education entries from user's existing resumes
    /// Returns empty array if user has no resumes or resumes have no education
    func loadEducationFromResumes() async throws -> [EducationFromProfile] {
        print("📚 Loading education from user's existing resumes...")

        // 1. Load user's resumes
        let resumeList = try await loadResumes(page: 0, perPage: 20)

        guard !resumeList.items.isEmpty else {
            print("ℹ️ User has no resumes, returning empty education list")
            return []
        }

        print("ℹ️ Found \(resumeList.items.count) resume(s), extracting education...")

        // 2. Collect all education items from all resumes
        var educationDict: [String: EducationFromProfile] = [:]

        for resume in resumeList.items {
            guard let education = resume.education,
                  let primaryItems = education.primary else {
                continue
            }

            // Extract education level from resume and convert to EducationLevelItem
            let educationLevel = education.level.map { level in
                EducationLevelItem(id: level.id, name: level.name)
            }

            // 3. Transform ResumeEducationItem → EducationFromProfile
            for item in primaryItems {
                // 🐞 CRITICAL FIX: Deduplicate ONLY by name + year
                // Ignore ID, organization, result differences
                // User should see unique educations as they appear on HH.ru profile

                let normalizedName = item.name.lowercased().trimmingCharacters(in: .whitespaces)
                let deduplicationKey = "\(normalizedName)_\(item.year ?? 0)"

                // Skip if already added (strict deduplication)
                if let existing = educationDict[deduplicationKey] {
                    print("⚠️ Skipping duplicate: \(item.name) (\(item.year ?? 0)) - already have '\(existing.name)'")
                    continue
                }

                // Use ID if available, otherwise use deduplication key
                let finalId = item.id ?? UUID().uuidString

                // Transform to EducationFromProfile format
                let educationEntry = EducationFromProfile(
                    id: finalId,
                    name: item.name,
                    nameId: item.nameId,
                    organization: item.organization,
                    organizationId: item.organizationId,
                    result: item.result,
                    resultId: item.resultId,
                    year: item.year,
                    faculty: item.organization, // organization maps to faculty
                    form: nil, // form not available in ResumeEducationItem
                    educationLevel: educationLevel
                )

                print("✅ Adding unique education: \(item.name) (\(item.year ?? 0))")
                educationDict[deduplicationKey] = educationEntry
            }
        }

        let result = Array(educationDict.values)
        print("✅ Extracted \(result.count) unique education(s) from resumes")

        return result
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
        let bodyData: Data
        do {
            bodyData = try JSONSerialization.data(withJSONObject: body)
            request.httpBody = bodyData
        } catch {
            throw APIError.decodingFailed(error)
        }

        // 📝 LOG REQUEST
        print("➡️ REQUEST: POST \(url.absoluteString)")
        if let bodyString = String(data: bodyData, encoding: .utf8) {
            if let prettyData = try? JSONSerialization.jsonObject(with: bodyData),
               let prettyPrinted = try? JSONSerialization.data(withJSONObject: prettyData, options: .prettyPrinted),
               let prettyString = String(data: prettyPrinted, encoding: .utf8) {
                print("📦 BODY:\n\(prettyString)")
            } else {
                print("📦 BODY: \(bodyString)")
            }
        }

        // Perform request
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        // 📝 LOG RESPONSE
        print("⬅️ RESPONSE: \(httpResponse.statusCode)")
        if let responseString = String(data: data, encoding: .utf8) {
            if let prettyData = try? JSONSerialization.jsonObject(with: data),
               let prettyPrinted = try? JSONSerialization.data(withJSONObject: prettyData, options: .prettyPrinted),
               let prettyString = String(data: prettyPrinted, encoding: .utf8) {
                print("📥 RAW RESPONSE:\n\(prettyString)")
            } else {
                print("📥 RAW RESPONSE: \(responseString)")
            }
        }

        // Handle HTTP errors
        switch httpResponse.statusCode {
        case 200...299:
            // Success - decode response
            // 🐞 Bug fix: Handle empty response body (201 Created with Location header)
            if data.isEmpty || data.count < 10 {
                print("⚠️ Empty or very small response body (\(data.count) bytes), checking Location header...")

                // Try to extract ID from Location header for resume creation
                if let locationURL = httpResponse.value(forHTTPHeaderField: "Location"),
                   let url = URL(string: locationURL),
                   let lastComponent = url.pathComponents.last,
                   responseType == CreateResumeResponse.self {
                    print("✅ Extracted resume ID from Location: \(lastComponent)")
                    let response = CreateResumeResponse(id: lastComponent, alternateUrl: locationURL)
                    return response as! T
                }

                print("❌ No Location header found or incompatible response type")
            }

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

    /// Performs a request without authentication (for public endpoints like dictionaries)
    private func performUnauthenticatedRequest<T: Codable>(
        endpoint: String,
        queryItems: [URLQueryItem],
        responseType: T.Type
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

        // Create request
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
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

        case 429:
            throw APIError.rateLimitExceeded

        case 500...599:
            throw APIError.serverError(httpResponse.statusCode)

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

        // 📝 LOG REQUEST
        print("➡️ REQUEST: GET \(url.absoluteString)")

        // Perform request
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        // 📝 LOG RESPONSE
        print("⬅️ RESPONSE: \(httpResponse.statusCode)")
        if let responseString = String(data: data, encoding: .utf8) {
            // 🐞 Bug fix: For critical endpoints, log full response to debug education structure
            if endpoint.contains("/conditions") || endpoint.contains("/resumes/") && !endpoint.contains("/similar_vacancies") {
                // Log full response for resume-related endpoints
                if let jsonData = try? JSONSerialization.jsonObject(with: data),
                   let prettyPrinted = try? JSONSerialization.data(withJSONObject: jsonData, options: .prettyPrinted),
                   let prettyString = String(data: prettyPrinted, encoding: .utf8) {
                    print("📥 FULL RESPONSE:\n\(prettyString)")
                } else {
                    print("📥 RAW RESPONSE:\n\(responseString)")
                }
            } else {
                // Only log first 500 chars for other GET requests to avoid spam
                let preview = responseString.prefix(500)
                print("📥 RAW RESPONSE (preview): \(preview)\(responseString.count > 500 ? "..." : "")")
            }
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
                print("❌ DECODING ERROR: \(error)")
                if let responseString = String(data: data, encoding: .utf8) {
                    print("📄 Full response for debugging:\n\(responseString)")
                }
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

// MARK: - User Profile

/// User profile from HH.ru API (/me endpoint)
struct UserProfile: Codable {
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
        case firstName = "first_name"
        case lastName = "last_name"
        case middleName = "middle_name"
        case email, phone
        case isApplicant = "is_applicant"
        case isEmployer = "is_employer"
    }
}

// MARK: - Resume Conditions

/// Response for resume creation conditions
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

    /// Get list of incomplete required fields
    func incompleteRequiredFields() -> [String] {
        guard let fields = fields else { return [] }

        return fields.compactMap { key, condition in
            if (condition.required ?? false) && !(condition.completed ?? false) {
                return key
            }
            return nil
        }
    }

    /// Check if resume is ready for publication
    var isReadyToPublish: Bool {
        // Try both possible field names from HH API
        if let ready = readyToPublish {
            return ready
        }
        if let canPub = canPublish {
            return canPub
        }
        // Fallback: check if all required fields are completed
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

// MARK: - Education From Profile

struct EducationFromProfile: Codable, Identifiable, Equatable {
    // 🐞 Bug fix: Use real HH.ru education ID instead of computed ID
    let id: String  // Real ID from HH.ru API
    let name: String
    let nameId: String?  // ID of educational institution
    let organization: String?
    let organizationId: String?  // ID of faculty/organization
    let result: String?
    let resultId: String?  // ID of specialization
    let year: Int?
    let faculty: String?
    let form: String?
    let educationLevel: EducationLevelItem?  // Education level from resume

    // Explicit initializer for manual creation
    init(id: String, name: String, nameId: String? = nil, organization: String? = nil, organizationId: String? = nil, result: String? = nil, resultId: String? = nil, year: Int? = nil, faculty: String? = nil, form: String? = nil, educationLevel: EducationLevelItem? = nil) {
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
        case educationLevel = "education_level"
        case result
        case resultId = "result_id"
        case year
        case faculty
        case form
    }
} 