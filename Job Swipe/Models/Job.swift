//
//  Job.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import Foundation

struct Job: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let company: String
    let location: String
    let salary: String
    let description: String
    let companyDescription: String  // Separate field for company information
    let requirements: [String]
    let responsibilities: [String]
    
    // Optional fields that might be useful
    let companyLogo: String?
    let employmentType: String? // "Full-time", "Part-time", "Contract", etc.
    let experience: String?     // "Entry Level", "Mid Level", "Senior", etc.
    let postedDate: String?     // ISO8601 date string from API

    // Work format fields
    let schedule: String?           // "Полный день", "Сменный график", etc.
    let workFormat: String?         // "Удаленная работа", "Офис", "Гибрид", etc.
    let workScheduleByDays: String? // "5/2", "2/2", "Гибкий", etc.

    // Location details
    let metro: String?              // Metro station name, e.g. "Павелецкая"

    // Verification status
    let trusted: Bool?              // Show verified badge if true

    // External application: vacancy accepts responses only via a third-party form
    // (e.g. ClearCompany, Workday). When non-nil, opening it in Safari is the
    // only way to apply — the standard /send_cv_on_vacancy/ endpoint will be rejected.
    let externalApplyUrl: String?
    // SuperJob vacancy page URL — used as fallback when externalApplyUrl is unknown
    // but the API rejected the response with an "external questionnaire" reason.
    let superJobUrl: String?

    init(id: String, title: String, company: String, location: String, salary: String, description: String, companyDescription: String, requirements: [String], responsibilities: [String], companyLogo: String? = nil, employmentType: String? = nil, experience: String? = nil, postedDate: String? = nil, schedule: String? = nil, workFormat: String? = nil, workScheduleByDays: String? = nil, metro: String? = nil, trusted: Bool? = nil, externalApplyUrl: String? = nil, superJobUrl: String? = nil) {
        self.id = id
        self.title = title
        self.company = company
        self.location = location
        self.salary = salary
        self.description = description
        self.companyDescription = companyDescription
        self.requirements = requirements
        self.responsibilities = responsibilities
        self.companyLogo = companyLogo
        self.employmentType = employmentType
        self.experience = experience
        self.postedDate = postedDate
        self.schedule = schedule
        self.workFormat = workFormat
        self.workScheduleByDays = workScheduleByDays
        self.metro = metro
        self.trusted = trusted
        self.externalApplyUrl = externalApplyUrl
        self.superJobUrl = superJobUrl
    }
} 