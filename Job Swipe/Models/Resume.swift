//
//  Resume.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import Foundation

struct Resume: Decodable, Identifiable, Equatable {
    let id: String
    let title: String?
    let updatedAt: String
    let url: String?
    let isPublished: Bool?
    let status: ResumeStatus?
    let area: SuperJobTown?
    let experience: SuperJobNamedItem?
    let education: ResumeEducation?
    let totalExperience: ResumeTotalExperience?
    let professionalRoles: [HHProfessionalRole]?
    let specializations: [ResumeSpecialization]?
    let progress: ResumeProgress?
    let skillSet: SkillSet?

    enum CodingKeys: String, CodingKey {
        case id
        case idCv = "id_cv"
        case lastProfession = "last_profession"
        case profession
        case dateLastModified = "date_last_modified"
        case datePublished = "date_published"
        case link
        case shortLink = "short_link"
        case published
        case town
        case experience
    }

    init(
        id: String,
        title: String?,
        updatedAt: String,
        url: String?,
        isPublished: Bool?,
        status: ResumeStatus?,
        area: SuperJobTown?,
        experience: SuperJobNamedItem?,
        education: ResumeEducation? = nil,
        totalExperience: ResumeTotalExperience? = nil,
        professionalRoles: [HHProfessionalRole]? = nil,
        specializations: [ResumeSpecialization]? = nil,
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
        if let idCv = try? container.decodeFlexibleString(forKey: .idCv) {
            id = idCv
        } else {
            id = try container.decodeFlexibleString(forKey: .id)
        }
        title = (try? container.decodeIfPresent(String.self, forKey: .lastProfession)) ??
            (try? container.decodeIfPresent(String.self, forKey: .profession))

        let modifiedTimestamp = (try? container.decodeIfPresent(Int.self, forKey: .dateLastModified)) ??
            (try? container.decodeIfPresent(Int.self, forKey: .datePublished))
        updatedAt = Resume.isoString(fromUnixTime: modifiedTimestamp)

        url = (try? container.decodeIfPresent(String.self, forKey: .link)) ??
            (try? container.decodeIfPresent(String.self, forKey: .shortLink))

        let publishedItem = try? container.decodeIfPresent(SuperJobNamedItem.self, forKey: .published)
        status = publishedItem.map { ResumeStatus(superJobItem: $0) }
        isPublished = publishedItem?.id == "1"
        area = try? container.decodeIfPresent(SuperJobTown.self, forKey: .town)
        experience = try? container.decodeIfPresent(SuperJobNamedItem.self, forKey: .experience)
        education = nil
        totalExperience = nil
        professionalRoles = nil
        specializations = nil
        progress = nil
        skillSet = nil
    }

    var formattedUpdatedDate: String {
        guard let date = DateUtility.parseISODate(updatedAt) else {
            return updatedAt
        }

        let displayFormatter = DateFormatter()
        displayFormatter.locale = Locale(identifier: "ru_RU")
        displayFormatter.dateStyle = .medium
        displayFormatter.timeStyle = .none
        return displayFormatter.string(from: date)
    }

    var statusText: String {
        status?.name ?? "Статус не указан"
    }

    private static func isoString(fromUnixTime timestamp: Int?) -> String {
        guard let timestamp, timestamp > 0 else {
            return ISO8601DateFormatter().string(from: Date())
        }
        return ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: TimeInterval(timestamp)))
    }
}

struct ResumeStatus: Codable, Equatable {
    let id: String
    let name: String

    init(id: String, name: String) {
        self.id = id
        self.name = name
    }

    init(superJobItem: SuperJobNamedItem) {
        switch superJobItem.id {
        case "1":
            id = "published"
        case "4":
            id = "blocked"
        case "100":
            id = "draft"
        case "0", "10":
            id = "not_published"
        default:
            id = superJobItem.id
        }
        name = superJobItem.title
    }
}

struct ResumeEducation: Codable, Equatable {
    let level: EducationLevel?
    let primary: [ResumeEducationItem]?
}

struct EducationLevel: Codable, Equatable {
    let id: String
    let name: String
}

struct ResumeEducationItem: Codable, Equatable {
    let id: String?
    let name: String
    let nameId: String?
    let organization: String?
    let organizationId: String?
    let result: String?
    let resultId: String?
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

struct ResumeTotalExperience: Codable, Equatable {
    let months: Int?

    var formattedExperience: String {
        guard let months else { return "Опыт не указан" }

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

struct ResumeListResponse: Decodable {
    let items: [Resume]
    let found: Int
    let pages: Int
    let page: Int
    let perPage: Int

    enum CodingKeys: String, CodingKey {
        case items, found, pages, page
        case perPage = "per_page"
    }

    init(items: [Resume], found: Int, pages: Int, page: Int, perPage: Int) {
        self.items = items
        self.found = found
        self.pages = pages
        self.page = page
        self.perPage = perPage
    }

    init(listResponse: SuperJobListResponse<Resume>, page: Int, perPage: Int) {
        self.items = listResponse.objects
        self.found = listResponse.total
        self.pages = listResponse.more ? page + 2 : page + 1
        self.page = page
        self.perPage = perPage
    }
}

struct HHProfessionalRole: Codable, Equatable {
    let id: String
    let name: String
}

struct ResumeSpecialization: Codable, Equatable {
    let id: String
    let name: String
}

struct ResumeProgress: Codable, Equatable {
    let mandatory: [String]?
    let recommended: [String]?
    let percentage: Int?

    var isReadyToPublish: Bool {
        mandatory?.isEmpty ?? true
    }

    var mandatoryFields: [String] {
        mandatory ?? []
    }
}

struct SkillWithLevel: Codable, Equatable {
    let name: String
    let level: String?
}

enum SkillSet: Codable, Equatable {
    case stringArray([String])
    case objectArray([SkillWithLevel])

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if let objectArray = try? container.decode([SkillWithLevel].self) {
            self = .objectArray(objectArray)
            return
        }

        if let stringArray = try? container.decode([String].self) {
            self = .stringArray(stringArray)
            return
        }

        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "skill_set is neither string array nor object array"
        )
    }
}
