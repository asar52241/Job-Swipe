//
//  Resume.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import Foundation

/// Resume model for HH.ru API responses
struct Resume: Codable, Identifiable, Equatable {
    let id: String
    let title: String?
    let updatedAt: String
    let url: String?
    let isPublished: Bool?
    let status: ResumeStatus?
    let area: HHArea?
    let experience: HHExperience?
    let education: ResumeEducation?
    let totalExperience: ResumeTotalExperience?
    // New fields from HH resume details
    let professionalRoles: [HHProfessionalRole]?
    let specializations: [ResumeSpecialization]?
    // Progress field - contains mandatory unfilled fields
    let progress: ResumeProgress?
    // 🔍 Debug: Skill set for reverse-engineering HH.ru API format
    let skillSet: SkillSet?

    enum CodingKeys: String, CodingKey {
        case id, title, url, area, experience, education
        case updatedAt = "updated_at"
        case isPublished = "published"
        case status
        case totalExperience = "total_experience"
        case professionalRoles = "professional_roles"
        case specializations = "specialization"
        case progress = "_progress"
        case skillSet = "skill_set"
    }
    
    init(
        id: String,
        title: String?,
        updatedAt: String,
        url: String?,
        isPublished: Bool?,
        status: ResumeStatus?,
        area: HHArea?,
        experience: HHExperience?,
        education: ResumeEducation?,
        totalExperience: ResumeTotalExperience?,
        professionalRoles: [HHProfessionalRole]?,
        specializations: [ResumeSpecialization]?,
        progress: ResumeProgress? = nil,
        skillSet: SkillSet? = nil
    ) {
        self.id = id
        self.title = title
        self.updatedAt = updatedAt
        self.url = url
        self.isPublished = isPublished
        self.status = status
        self.area = area
        self.experience = experience
        self.education = education
        self.totalExperience = totalExperience
        self.professionalRoles = professionalRoles
        self.specializations = specializations
        self.progress = progress
        self.skillSet = skillSet
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.title = try? container.decodeIfPresent(String.self, forKey: .title)
        self.updatedAt = (try? container.decode(String.self, forKey: .updatedAt)) ?? ""
        self.url = try? container.decodeIfPresent(String.self, forKey: .url)
        self.isPublished = try? container.decodeIfPresent(Bool.self, forKey: .isPublished)
        self.status = try? container.decodeIfPresent(ResumeStatus.self, forKey: .status)
        self.area = try? container.decodeIfPresent(HHArea.self, forKey: .area)
        // experience can be an object or an array; we only care about id/name form if present
        if let exp = try? container.decodeIfPresent(HHExperience.self, forKey: .experience) {
            self.experience = exp
        } else {
            // Ignore array form
            self.experience = nil
        }
        self.education = try? container.decodeIfPresent(ResumeEducation.self, forKey: .education)
        self.totalExperience = try? container.decodeIfPresent(ResumeTotalExperience.self, forKey: .totalExperience)
        self.professionalRoles = try? container.decodeIfPresent([HHProfessionalRole].self, forKey: .professionalRoles)
        self.specializations = try? container.decodeIfPresent([ResumeSpecialization].self, forKey: .specializations)
        self.progress = try? container.decodeIfPresent(ResumeProgress.self, forKey: .progress)
        // 🔍 Debug: Decode skill_set to understand HH.ru API format
        self.skillSet = try? container.decodeIfPresent(SkillSet.self, forKey: .skillSet)
    }
    
    /// Formatted last update date for display
    var formattedUpdatedDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZ"
        
        if let date = formatter.date(from: updatedAt) {
            let displayFormatter = DateFormatter()
            displayFormatter.locale = Locale(identifier: "ru_RU")
            displayFormatter.dateStyle = .medium
            displayFormatter.timeStyle = .none
            return displayFormatter.string(from: date)
        }
        
        return updatedAt
    }
    
    /// Status text for display
    var statusText: String {
        switch status?.id {
        case "published":
            return "Опубликовано"
        case "blocked":
            return "Заблокировано"
        case "not_published":
            return "Не опубликовано"
        default:
            return "Неизвестно"
        }
    }
}

/// Resume status from HH.ru API
struct ResumeStatus: Codable, Equatable {
    let id: String
    let name: String
}

/// Resume education information
struct ResumeEducation: Codable, Equatable {
    let level: EducationLevel?
    let primary: [ResumeEducationItem]?
}

struct EducationLevel: Codable, Equatable {
    let id: String
    let name: String
}

struct ResumeEducationItem: Codable, Equatable {
    // 🐞 Bug fix: Added ID fields to support referencing existing education
    let id: String?  // ID of the education entry itself (if exists in profile)
    let name: String
    let nameId: String?  // ID of the educational institution
    let organization: String?
    let organizationId: String?  // ID of the faculty/organization
    let result: String?
    let resultId: String?  // ID of the specialization
    let year: Int?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case nameId = "name_id"
        case organization
        case organizationId = "organization_id"
        case result
        case resultId = "result_id"
        case year
    }
}

/// Resume total experience information
struct ResumeTotalExperience: Codable, Equatable {
    let months: Int?
    
    enum CodingKeys: String, CodingKey {
        case months
    }
    
    init(months: Int?) {
        self.months = months
    }
    
    init(from decoder: Decoder) throws {
        // Try to decode as a single integer (HH.ru often returns total_experience as months Int)
        if let singleValue = try? decoder.singleValueContainer(),
           let intValue = try? singleValue.decode(Int.self) {
            self.months = intValue
            return
        }
        
        // Fallback: decode as an object { "months": Int }
        let container = try? decoder.container(keyedBy: CodingKeys.self)
        self.months = try container?.decodeIfPresent(Int.self, forKey: .months)
    }
    
    func encode(to encoder: Encoder) throws {
        // Encode as integer months for simplicity
        var singleValue = encoder.singleValueContainer()
        try singleValue.encode(months)
    }
    
    /// Formatted experience text for display
    var formattedExperience: String {
        guard let months = months else { return "Опыт не указан" }
        
        let years = months / 12
        let remainingMonths = months % 12
        
        if years == 0 {
            return "\(remainingMonths) мес."
        } else if remainingMonths == 0 {
            return "\(years) лет"
        } else {
            return "\(years) лет \(remainingMonths) мес."
        }
    }
}

/// Response model for fetching resumes from HH.ru
struct ResumeListResponse: Codable {
    let items: [Resume]
    let found: Int
    let pages: Int
    let page: Int
    let perPage: Int
    
    enum CodingKeys: String, CodingKey {
        case items, found, pages, page
        case perPage = "per_page"
    }
} 

// New: HH professional role (id/name) used for vacancy filtering
struct HHProfessionalRole: Codable, Equatable {
    let id: String
    let name: String
}

// New: Resume specialization structure returned in resume details
struct ResumeSpecialization: Codable, Equatable {
    let id: String
    let name: String
}

/// Resume progress - tracks mandatory unfilled fields
struct ResumeProgress: Codable, Equatable {
    let mandatory: [String]?
    let recommended: [String]?
    let percentage: Int?

    /// Check if resume is ready for publication (all mandatory fields filled)
    var isReadyToPublish: Bool {
        return mandatory?.isEmpty ?? true
    }

    /// Get list of mandatory fields that are not yet filled
    var mandatoryFields: [String] {
        return mandatory ?? []
    }
}

// MARK: - 🔍 Debug: Skill Set Structures for API Format Discovery

/// Individual skill with optional proficiency level
struct SkillWithLevel: Codable, Equatable {
    let name: String
    let level: String?
}

/// Flexible enum to handle different possible skill_set formats from HH.ru API
enum SkillSet: Codable, Equatable {
    case stringArray([String])
    case objectArray([SkillWithLevel])

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        // Try decoding as array of objects with levels (most likely format)
        if let objectArray = try? container.decode([SkillWithLevel].self) {
            print("🔍 SKILL_SET FORMAT DISCOVERED: Array of objects with levels")
            for skill in objectArray.prefix(3) {
                print("   - \(skill.name): \(skill.level ?? "no level")")
            }
            self = .objectArray(objectArray)
            return
        }

        // Fallback to string array (current simple format)
        if let stringArray = try? container.decode([String].self) {
            print("🔍 SKILL_SET FORMAT DISCOVERED: Array of strings (no levels)")
            print("🔍 Sample: \(stringArray.prefix(3))")
            self = .stringArray(stringArray)
            return
        }

        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "skill_set is neither string array nor object array"
        )
    }
}