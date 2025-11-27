//
//  ResumeWizard.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 24.11.2025.
//

import Foundation

// MARK: - Resume Wizard Step
enum ResumeWizardStep: Int, CaseIterable {
    case profession = 0
    case personalData = 1
    case education = 2
    case skills = 3
    case experience = 4

    var title: String {
        switch self {
        case .profession: return "Профессия"
        case .personalData: return "Личные данные"
        case .education: return "Образование"
        case .skills: return "Навыки"
        case .experience: return "Опыт работы"
        }
    }

    var stepNumber: Int {
        return rawValue + 1
    }

    static var totalSteps: Int {
        return allCases.count
    }
}

// MARK: - Resume Wizard Data
/// Container for all data collected during the resume creation wizard
class ResumeWizardData: ObservableObject {
    // Step 1: Profession
    @Published var position: String = ""
    @Published var selectedProfessionalRole: ProfessionalRoleItem?
    @Published var selectedSpecialization: SpecializationItem? // deprecated - use selectedSpecializations
    @Published var selectedSpecializations: [ProfessionalRoleItem] = [] // 0-5 specializations
    @Published var isOtherSpecializationSelected: Bool = false // "Другое" checkbox

    // Step 2: Personal Data
    @Published var lastName: String = ""
    @Published var firstName: String = ""
    @Published var middleName: String = ""
    @Published var gender: Gender = .male
    @Published var birthDate: Date = Calendar.current.date(byAdding: .year, value: -25, to: Date()) ?? Date()
    @Published var selectedArea: AreaItem?
    @Published var phone: String = ""
    @Published var email: String = ""
    @Published var citizenships: [CitizenshipItem] = [] // Up to 3 citizenships
    @Published var workPermit: [WorkPermitItem] = []

    // Step 3: Education
    @Published var educationLevel: EducationLevelItem?
    @Published var educationItems: [EducationEntry] = []

    // Step 4: Skills
    @Published var skills: [SkillEntry] = []

    // Step 5: Experience
    @Published var hasExperience: Bool = true
    @Published var experienceItems: [ExperienceEntry] = []

    // Additional required fields for publishing (with defaults)
    // These are typically required by HH.ru but not collected in wizard for now
    // Note: These might be arrays or single objects depending on API requirements
    @Published var employmentTypes: [String] = ["full"] // full, part, project, volunteer, probation
    @Published var scheduleTypes: [String] = ["fullDay"] // fullDay, shift, flexible, remote, flyInFlyOut
    @Published var relocation: String = "living_or_relocation" // no_relocation, relocation_possible, relocation_desirable, living_or_relocation
    @Published var businessTripReadiness: String = "ready" // never, sometimes, ready
    @Published var travelTime: String = "any" // any, less_than_hour, from_hour_to_one_and_half, from_one_and_half_to_two

    /// Converts wizard data to HH.ru API resume format
    func toAPIFormat() -> [String: Any] {
        var result: [String: Any] = [:]

        // Position (title) - REQUIRED
        // User can either select from professional_roles list OR type custom text
        if !position.isEmpty {
            result["title"] = position
        } else if let role = selectedProfessionalRole {
            result["title"] = role.name
        }

        // Professional roles - OPTIONAL
        // ⚠️ IMPORTANT: HH.ru deprecated "specialization" field
        // Now use "professional_roles" for both roles AND specializations
        // Can send multiple roles/specializations as array

        var professionalRoles: [[String: String]] = []

        // Add explicitly selected role (if any)
        if let role = selectedProfessionalRole {
            professionalRoles.append(["id": role.id])
        }

        // Add all selected specializations (0-5 items)
        // These are also sent as professional_roles, not as separate "specialization" field
        for spec in selectedSpecializations {
            // Avoid duplicates (if user selected both parent role and sub-role)
            if !professionalRoles.contains(where: { $0["id"] == spec.id }) {
                professionalRoles.append(["id": spec.id])
            }
        }

        // Send combined array (role + specializations)
        if !professionalRoles.isEmpty {
            result["professional_roles"] = professionalRoles
        }

        // Personal info
        result["last_name"] = lastName
        result["first_name"] = firstName
        if !middleName.isEmpty {
            result["middle_name"] = middleName
        }

        // Gender
        result["gender"] = ["id": gender.apiValue]

        // Birth date
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        result["birth_date"] = formatter.string(from: birthDate)

        // Area
        if let area = selectedArea {
            result["area"] = ["id": area.id]
        }

        // Contacts
        // 🐞 Bug fix: HH.ru API requires at least one contact to be marked as "preferred"
        // 🐞 Bug fix: Phone must be split into country/city/number, NOT "formatted"
        var contacts: [[String: Any]] = []
        if !phone.isEmpty {
            // Parse phone number: e.g. "79266140564" -> country="7", city="926", number="6140564"
            let phoneValue = parsePhoneNumber(phone)
            contacts.append([
                "type": ["id": "cell"],
                "value": phoneValue,
                "preferred": true  // Mark first contact as preferred
            ])
        }
        if !email.isEmpty {
            contacts.append([
                "type": ["id": "email"],
                "value": email,
                "preferred": contacts.isEmpty  // If no phone, mark email as preferred
            ])
        }
        if !contacts.isEmpty {
            result["contact"] = contacts
        }

        // Citizenship (up to 3 allowed)
        if !citizenships.isEmpty {
            result["citizenship"] = citizenships.map { ["id": $0.id] }
        }

        // Work permit
        if !workPermit.isEmpty {
            result["work_ticket"] = workPermit.map { ["id": $0.id] }
        }

        // Education
        if let level = educationLevel {
            // 🐞 Bug fix: education.level must include both id and name
            // 🐞 Bug fix: education.primary is REQUIRED (even if empty array)
            // 🐞 Bug fix: For existing education from profile, send only {"id": "..."} to avoid duplication
            let education: [String: Any] = [
                "level": [
                    "id": level.id,
                    "name": level.name
                ],
                "primary": educationItems.map { item -> [String: Any] in
                    // Check if this is existing education from profile
                    if let existingId = item.existingEducationId {
                        // 🐞 CRITICAL: Existing education - send ONLY the ID
                        // This prevents duplicate education entries on HH.ru
                        print("📚 Using existing education ID: \(existingId)")
                        return ["id": existingId]
                    } else {
                        // 🐞 New education: send full data (no ID)
                        // Validation: ensure we're not accidentally sending both ID and fields
                        assert(item.existingEducationId == nil, "❌ VALIDATION ERROR: Cannot send both ID and full education fields")

                        var entry: [String: Any] = [
                            "name": item.institutionName
                        ]
                        if !item.faculty.isEmpty {
                            entry["organization"] = item.faculty
                        }
                        if !item.specialization.isEmpty {
                            entry["result"] = item.specialization
                        }
                        if let year = item.graduationYear {
                            entry["year"] = year
                        }
                        print("📚 Creating new education: \(item.institutionName)")
                        return entry
                    }
                }
            ]

            result["education"] = education
        }

        // Language - MANDATORY field for HH.ru
        // Default to Russian (native level) if not specified
        result["language"] = [
            [
                "id": "rus",  // Russian language code
                "level": ["id": "l1"]  // Native level
            ]
        ]

        // ⚠️ TEMPORARILY COMMENTED OUT - Testing if these fields are required
        // The API returned 400 errors for employment and schedule with invalid format
        // Need to verify correct format from API documentation

        // Employment and schedule - commenting out to test if truly required
        // result["employment"] = employmentTypes.map { ["id": $0] }
        // result["schedule"] = scheduleTypes.map { ["id": $0] }

        // Other preference fields - also commenting out for now
        // result["relocation"] = ["type": ["id": relocation]]
        // result["business_trip_readiness"] = ["id": businessTripReadiness]
        // result["travel_time"] = ["id": travelTime]

        // Skills
        if !skills.isEmpty {
            result["skill_set"] = skills.map { $0.name }
        }

        // Experience
        if hasExperience && !experienceItems.isEmpty {
            result["experience"] = experienceItems.map { item in
                var entry: [String: Any] = [
                    "company": item.companyName,
                    "position": item.position
                ]

                let dateFormatter = DateFormatter()
                dateFormatter.dateFormat = "yyyy-MM-dd"
                entry["start"] = dateFormatter.string(from: item.startDate)

                if !item.isCurrentJob, let endDate = item.endDate {
                    entry["end"] = dateFormatter.string(from: endDate)
                }

                if !item.description.isEmpty {
                    entry["description"] = item.description
                }

                return entry
            }
        }

        return result
    }

    /// Parses Russian phone number into HH.ru API format
    /// Example: "79266140564" -> {"country": "7", "city": "926", "number": "6140564"}
    private func parsePhoneNumber(_ phone: String) -> [String: String] {
        // Remove all non-numeric characters
        let digitsOnly = phone.filter { $0.isNumber }

        // Russian phone format: 7 (country) + 3 (city code) + 7 (number)
        // Example: 79266140564 -> country=7, city=926, number=6140564
        if digitsOnly.hasPrefix("7") && digitsOnly.count == 11 {
            let country = String(digitsOnly.prefix(1))  // "7"
            let city = String(digitsOnly.dropFirst().prefix(3))  // "926"
            let number = String(digitsOnly.dropFirst(4))  // "6140564"

            return [
                "country": country,
                "city": city,
                "number": number
            ]
        } else if digitsOnly.hasPrefix("8") && digitsOnly.count == 11 {
            // Convert 8xxx format to 7xxx
            let country = "7"
            let city = String(digitsOnly.dropFirst().prefix(3))
            let number = String(digitsOnly.dropFirst(4))

            return [
                "country": country,
                "city": city,
                "number": number
            ]
        } else {
            // Fallback: if format is unknown, try to parse anyway
            // Assume country code is first 1-2 digits, city is next 3, rest is number
            if digitsOnly.count >= 7 {
                let country = String(digitsOnly.prefix(min(2, digitsOnly.count - 7)))
                let remainingAfterCountry = digitsOnly.dropFirst(country.count)
                let city = String(remainingAfterCountry.prefix(3))
                let number = String(remainingAfterCountry.dropFirst(3))

                return [
                    "country": country,
                    "city": city,
                    "number": number
                ]
            } else {
                // Invalid phone number - return as-is
                return ["formatted": phone]
            }
        }
    }
}

// MARK: - Gender
enum Gender: String, CaseIterable, Identifiable {
    case male = "male"
    case female = "female"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .male: return "Мужской"
        case .female: return "Женский"
        }
    }

    var apiValue: String {
        return rawValue
    }
}

// MARK: - Professional Role Item
struct ProfessionalRoleItem: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    var roles: [ProfessionalRoleItem]?

    enum CodingKeys: String, CodingKey {
        case id, name, roles
    }
}

// MARK: - Specialization Item
struct SpecializationItem: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    var specializations: [SpecializationItem]?
}

// MARK: - Area Item (City/Region)
struct AreaItem: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    let parentId: String?
    var areas: [AreaItem]?

    enum CodingKeys: String, CodingKey {
        case id, name, areas
        case parentId = "parent_id"
    }
}

// MARK: - Citizenship Item
struct CitizenshipItem: Codable, Identifiable, Equatable {
    let id: String
    let name: String
}

// MARK: - Work Permit Item
struct WorkPermitItem: Codable, Identifiable, Equatable {
    let id: String
    let name: String
}

// MARK: - Education Level Item
struct EducationLevelItem: Codable, Identifiable, Equatable {
    let id: String
    let name: String
}

// MARK: - Education Entry
struct EducationEntry: Identifiable, Equatable {
    let id: UUID = UUID()

    // 🐞 Bug fix: Support both existing education (from profile with HH ID) and new education
    var existingEducationId: String?  // If set, this is education from HH profile - use ID only

    // Full fields for new education (only used if existingEducationId is nil)
    var institutionName: String = ""
    var faculty: String = ""
    var specialization: String = ""
    var graduationYear: Int?
    var city: String = ""

    /// Check if this is an existing education from HH profile
    var isExistingEducation: Bool {
        existingEducationId != nil
    }
}

// MARK: - Skill Entry
struct SkillEntry: Identifiable, Equatable, Hashable {
    let id: UUID = UUID()
    var name: String
    var level: SkillLevel = .intermediate

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

enum SkillLevel: String, CaseIterable, Identifiable {
    case basic = "basic"
    case intermediate = "intermediate"
    case advanced = "advanced"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .basic: return "Базовый"
        case .intermediate: return "Средний"
        case .advanced: return "Продвинутый"
        }
    }
}

// MARK: - Experience Entry
struct ExperienceEntry: Identifiable, Equatable {
    let id: UUID = UUID()
    var companyName: String = ""
    var position: String = ""
    var startDate: Date = Date()
    var endDate: Date? = nil
    var isCurrentJob: Bool = false
    var description: String = ""
}

// MARK: - Skill Suggestion
struct SkillSuggestion: Codable, Identifiable, Equatable {
    let id: String
    let text: String
}

// MARK: - Popular Professions
struct PopularProfession: Identifiable {
    let id: String
    let name: String
    let icon: String

    static let defaults: [PopularProfession] = [
        PopularProfession(id: "96", name: "Программист", icon: "laptopcomputer"),
        PopularProfession(id: "10", name: "Аналитик", icon: "chart.bar"),
        PopularProfession(id: "156", name: "Менеджер", icon: "person.3"),
        PopularProfession(id: "134", name: "Маркетолог", icon: "megaphone"),
        PopularProfession(id: "38", name: "Дизайнер", icon: "paintpalette"),
        PopularProfession(id: "17", name: "Бухгалтер", icon: "banknote"),
        PopularProfession(id: "69", name: "Инженер", icon: "wrench.and.screwdriver"),
        PopularProfession(id: "8", name: "Администратор", icon: "building.2"),
        PopularProfession(id: "1", name: "Продажи", icon: "cart"),
        PopularProfession(id: "147", name: "HR-специалист", icon: "person.badge.plus")
    ]
}

// MARK: - API Responses

/// Response for professional roles dictionary
struct ProfessionalRolesResponse: Codable {
    let categories: [ProfessionalRoleItem]
}

/// Response for areas dictionary
struct AreasResponse: Codable {
    let items: [AreaItem]

    init(from decoder: Decoder) throws {
        // Areas endpoint returns array directly, not wrapped object
        let container = try decoder.singleValueContainer()
        self.items = try container.decode([AreaItem].self)
    }
}

/// Response for dictionaries endpoint
struct DictionariesResponse: Codable {
    let educationLevel: [EducationLevelItem]?
    let gender: [GenderItem]?
    let citizenship: [CitizenshipItem]?
    let workTicket: [WorkPermitItem]?

    enum CodingKeys: String, CodingKey {
        case educationLevel = "education_level"
        case gender
        case citizenship
        case workTicket = "work_ticket"
    }
}

struct GenderItem: Codable {
    let id: String
    let name: String
}

/// Response for skill suggestions
struct SkillSuggestionsResponse: Codable {
    let items: [SkillSuggestion]
}

/// Response for resume creation
struct CreateResumeResponse: Codable {
    let id: String
    let alternateUrl: String?

    enum CodingKeys: String, CodingKey {
        case id
        case alternateUrl = "alternate_url"
    }
}
