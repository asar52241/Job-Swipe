//
//  ResumeWizardViewModel.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 24.11.2025.
//

import Foundation
import Combine

@MainActor
class ResumeWizardViewModel: ObservableObject {
    // MARK: - Published Properties

    @Published var currentStep: ResumeWizardStep = .profession
    var wizardData = ResumeWizardData()

    // Loading states
    @Published var isLoading: Bool = false
    @Published var isSubmitting: Bool = false

    // Error handling
    @Published var errorMessage: String?
    @Published var showError: Bool = false

    // Success state
    @Published var isCompleted: Bool = false
    @Published var createdResumeId: String?

    // Specialization screen (shown when user types text without selecting role)
    @Published var showSpecializationScreen: Bool = false

    // Dictionaries data
    @Published var professionalRoles: [ProfessionalRoleItem] = []
    @Published var areas: [AreaItem] = []
    @Published var flatAreas: [AreaItem] = []
    @Published var educationLevels: [EducationLevelItem] = []
    @Published var citizenships: [CitizenshipItem] = []
    @Published var workPermits: [WorkPermitItem] = []

    // Education from profile
    @Published var educationsFromProfile: [EducationFromProfile] = []
    @Published var selectedEducationsFromProfile: Set<String> = [] // IDs of selected educations

    // Suggestions
    @Published var positionSuggestions: [SkillSuggestion] = []
    @Published var skillSuggestions: [SkillSuggestion] = []

    // Search states
    @Published var professionSearchText: String = ""
    @Published var specializationSearchText: String = ""
    @Published var areaSearchText: String = ""
    @Published var skillSearchText: String = ""

    // User profile data (pre-fill)
    @Published var userProfile: UserProfile?

    // MARK: - Private Properties

    private let apiService: APIService
    private var cancellables = Set<AnyCancellable>()

    // Debounce for search
    private var searchDebounceTask: Task<Void, Never>?

    // MARK: - Initialization

    init(apiService: APIService = APIService.shared) {
        self.apiService = apiService

        // Forward wizardData's objectWillChange to this view model's objectWillChange
        wizardData.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }.store(in: &cancellables)

        setupBindings()
    }

    // MARK: - Setup

    private func setupBindings() {
        // Debounce profession search
        $professionSearchText
            .debounce(for: .milliseconds(300), scheduler: DispatchQueue.main)
            .removeDuplicates()
            .sink { [weak self] text in
                guard let self = self, !text.isEmpty else {
                    self?.positionSuggestions = []
                    return
                }
                Task {
                    await self.searchPositions(text: text)
                }
            }
            .store(in: &cancellables)

        // Debounce skill search
        $skillSearchText
            .debounce(for: .milliseconds(300), scheduler: DispatchQueue.main)
            .removeDuplicates()
            .sink { [weak self] text in
                guard let self = self, !text.isEmpty else {
                    self?.skillSuggestions = []
                    return
                }
                Task {
                    await self.searchSkills(text: text)
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Navigation

    func nextStep() {
        // ✅ If on profession step and user typed text without selecting from list,
        // save the typed text as position (custom profession title)
        if currentStep == .profession && wizardData.position.isEmpty && !professionSearchText.isEmpty {
            wizardData.position = professionSearchText.trimmingCharacters(in: .whitespaces)
        }

        guard validateCurrentStep() else { return }

        // ✅ Special handling for profession step (like HH.ru)
        if currentStep == .profession {
            if wizardData.selectedProfessionalRole == nil {
                // User typed text without selecting role → show specialization screen
                showSpecializationScreen = true
                return
            } else {
                // User selected a specific role → skip specialization, go to next step
                // (fall through to regular navigation logic below)
            }
        }

        if let nextStep = ResumeWizardStep(rawValue: currentStep.rawValue + 1) {
            currentStep = nextStep
        } else {
            // Last step - submit resume
            submitResume()
        }
    }

    func previousStep() {
        if let prevStep = ResumeWizardStep(rawValue: currentStep.rawValue - 1) {
            currentStep = prevStep

            // Reset profession selection when returning to Step 1
            if prevStep == .profession {
                resetProfessionSelection()
            }
        }
    }

    // MARK: - Reset Methods

    /// Resets profession selection to initial state
    /// Called when user navigates back to Step 1 from subsequent steps
    private func resetProfessionSelection() {
        wizardData.selectedProfessionalRole = nil
        wizardData.selectedSpecialization = nil
        wizardData.position = ""
        professionSearchText = ""
        positionSuggestions = []
    }

    func goToStep(_ step: ResumeWizardStep) {
        let previousStep = currentStep
        currentStep = step

        // Reset profession selection when navigating back to Step 1 from a later step
        if step == .profession && previousStep.rawValue > ResumeWizardStep.profession.rawValue {
            resetProfessionSelection()
        }
    }

    /// Called when user finishes specialization selection (0-5 specializations allowed)
    func finishSpecializationSelection() {
        showSpecializationScreen = false
        // Move to next step (Personal Data)
        currentStep = .personalData
    }

    // MARK: - Specialization Management

    func toggleSpecialization(_ role: ProfessionalRoleItem) {
        if let index = wizardData.selectedSpecializations.firstIndex(where: { $0.id == role.id }) {
            // Already selected - remove it
            wizardData.selectedSpecializations.remove(at: index)
        } else {
            // Not selected - add it (if not at limit)
            if wizardData.selectedSpecializations.count < 5 {
                wizardData.selectedSpecializations.append(role)
            }
        }
    }

    func isSpecializationSelected(_ role: ProfessionalRoleItem) -> Bool {
        wizardData.selectedSpecializations.contains(where: { $0.id == role.id })
    }

    func toggleOtherSpecialization() {
        wizardData.isOtherSpecializationSelected.toggle()
    }

    /// Filter professional roles by specialization search text
    func filteredProfessionalRoles() -> [ProfessionalRoleItem] {
        if specializationSearchText.isEmpty {
            return professionalRoles
        }

        let lowercased = specializationSearchText.lowercased()
        var filtered: [ProfessionalRoleItem] = []

        for category in professionalRoles {
            if let roles = category.roles {
                let matchingRoles = roles.filter { $0.name.lowercased().contains(lowercased) }
                if !matchingRoles.isEmpty {
                    // Create a copy of category with only matching roles
                    var filteredCategory = category
                    filteredCategory.roles = matchingRoles
                    filtered.append(filteredCategory)
                }
            }
        }

        return filtered
    }

    /// Check if any specialization or "Other" is selected
    var hasAnySpecializationSelected: Bool {
        !wizardData.selectedSpecializations.isEmpty || wizardData.isOtherSpecializationSelected
    }

    var canGoNext: Bool {
        validateCurrentStep()
    }

    var canGoPrevious: Bool {
        currentStep.rawValue > 0
    }

    var isLastStep: Bool {
        currentStep == .experience
    }

    var progress: Double {
        Double(currentStep.rawValue + 1) / Double(ResumeWizardStep.totalSteps)
    }

    // MARK: - Validation

    func validateCurrentStep() -> Bool {
        switch currentStep {
        case .profession:
            // ✅ Profession title is required, professional_roles.id is optional
            // User can either select from list OR just type custom text
            // Check both position (selected) AND professionSearchText (typing)
            let hasPosition = !wizardData.position.trimmingCharacters(in: .whitespaces).isEmpty
            let hasSearchText = !professionSearchText.trimmingCharacters(in: .whitespaces).isEmpty
            return hasPosition || hasSearchText

        case .personalData:
            return !wizardData.firstName.isEmpty &&
                   !wizardData.lastName.isEmpty &&
                   wizardData.selectedArea != nil &&
                   (!wizardData.phone.isEmpty || !wizardData.email.isEmpty) &&
                   !wizardData.citizenships.isEmpty

        case .education:
            // At least one valid education entry is required
            // (from profile OR manually added with all required fields)

            // Check if user has selected at least one education from profile
            let hasSelectedFromProfile = !selectedEducationsFromProfile.isEmpty

            // Check if user has manually added at least one valid education
            let hasValidManualEducation = !wizardData.educationItems.isEmpty &&
                                         wizardData.educationItems.allSatisfy { $0.isValid || $0.isExistingEducation }

            // Valid if EITHER has profile selection OR has valid manual education
            return hasSelectedFromProfile || hasValidManualEducation

        case .skills:
            // Skills are optional
            return true

        case .experience:
            // Experience is optional (user can mark "no experience")
            return true
        }
    }

    // MARK: - Data Loading

    func loadInitialData() async {
        isLoading = true
        errorMessage = nil

        do {
            // Load all dictionaries in parallel
            async let rolesTask = apiService.getProfessionalRoles()
            async let areasTask = apiService.getAreas()
            async let dictsTask = apiService.getDictionaries()
            async let educationsTask = apiService.loadEducationFromResumes()
            async let citizenshipsTask = apiService.getCitizenships()

            let (roles, areas, dicts, educations, citizenships) = try await (rolesTask, areasTask, dictsTask, educationsTask, citizenshipsTask)

            self.professionalRoles = roles
            self.areas = areas
            self.flatAreas = flattenAreas(areas)

            if let levels = dicts.educationLevel {
                self.educationLevels = levels
                print("✅ Loaded \(levels.count) education level(s)")
            } else {
                print("⚠️ No education levels in dictionaries response")
            }

            // ✅ Citizenship now loaded from /areas/countries
            self.citizenships = citizenships
            print("✅ Loaded \(citizenships.count) citizenship(s) from /areas/countries")

            if let workTickets = dicts.workTicket {
                self.workPermits = workTickets
                print("✅ Loaded \(workTickets.count) work permit(s)")
            } else {
                print("⚠️ No work permits in dictionaries response")
            }

            // Load educations from user's existing resumes
            self.educationsFromProfile = educations
            print("✅ Loaded \(educations.count) education(s) from profile")

            // Try to load user profile for pre-filling
            await loadUserProfile()

            isLoading = false
        } catch {
            isLoading = false
            errorMessage = "Не удалось загрузить данные: \(error.localizedDescription)"
            showError = true
            print("❌ Failed to load wizard data: \(error)")
        }
    }

    private func loadUserProfile() async {
        do {
            let profile = try await apiService.getUserProfile()
            self.userProfile = profile

            // Pre-fill data from profile
            if let firstName = profile.firstName, wizardData.firstName.isEmpty {
                wizardData.firstName = firstName
            }
            if let lastName = profile.lastName, wizardData.lastName.isEmpty {
                wizardData.lastName = lastName
            }
            if let middleName = profile.middleName, wizardData.middleName.isEmpty {
                wizardData.middleName = middleName
            }
            if let email = profile.email, wizardData.email.isEmpty {
                wizardData.email = email
            }
            if let phone = profile.phone, wizardData.phone.isEmpty {
                wizardData.phone = phone
            }
        } catch {
            print("⚠️ Could not load user profile: \(error)")
            // Not critical, continue without pre-filling
        }
    }

    // MARK: - Search

    private func searchPositions(text: String) async {
        do {
            let suggestions = try await apiService.getPositionSuggestions(text: text)
            self.positionSuggestions = suggestions
        } catch {
            print("⚠️ Position search failed: \(error)")
        }
    }

    private func searchSkills(text: String) async {
        do {
            let suggestions = try await apiService.getSkillSuggestions(text: text)
            self.skillSuggestions = suggestions
        } catch {
            print("⚠️ Skill search failed: \(error)")
        }
    }

    // MARK: - Helpers

    private func flattenAreas(_ areas: [AreaItem]) -> [AreaItem] {
        var result: [AreaItem] = []

        for area in areas {
            if let subAreas = area.areas, !subAreas.isEmpty {
                // This is a country/region with sub-areas - recurse but don't add this node
                result.append(contentsOf: flattenAreas(subAreas))
            } else {
                // This is a leaf node (actual city) - add it
                result.append(area)
            }
        }

        return result
    }

    func filterAreas(searchText: String) -> [AreaItem] {
        if searchText.isEmpty {
            // Return top 15 major cities when no search
            let topCityIds = [
                "1",   // Москва
                "2",   // Санкт-Петербург
                "88",  // Казань
                "66",  // Нижний Новгород
                "76",  // Новосибирск
                "4",   // Екатеринбург
                "78",  // Челябинск
                "54",  // Ростов-на-Дону
                "113", // Самара
                "80",  // Омск
                "64",  // Красноярск
                "104", // Уфа
                "151", // Воронеж
                "97",  // Пермь
                "72"   // Волгоград
            ]
            return flatAreas.filter { area in
                topCityIds.contains(area.id)
            }
        }

        let lowercased = searchText.lowercased()
        return flatAreas.filter { $0.name.lowercased().contains(lowercased) }
    }

    func filterProfessionalRoles(searchText: String) -> [ProfessionalRoleItem] {
        if searchText.isEmpty {
            return professionalRoles
        }

        let lowercased = searchText.lowercased()
        var result: [ProfessionalRoleItem] = []

        for category in professionalRoles {
            if category.name.lowercased().contains(lowercased) {
                result.append(category)
            }

            if let roles = category.roles {
                let matchingRoles = roles.filter { $0.name.lowercased().contains(lowercased) }
                result.append(contentsOf: matchingRoles)
            }
        }

        return result
    }

    // MARK: - Skills Management

    func addSkill(_ name: String) {
        guard !name.isEmpty else { return }
        guard !wizardData.skills.contains(where: { $0.name.lowercased() == name.lowercased() }) else { return }

        let skill = SkillEntry(name: name)
        wizardData.skills.append(skill)
        skillSearchText = ""
        skillSuggestions = []
    }

    func removeSkill(_ skill: SkillEntry) {
        wizardData.skills.removeAll { $0.id == skill.id }
    }

    func updateSkillLevel(_ skill: SkillEntry, level: SkillLevel) {
        if let index = wizardData.skills.firstIndex(where: { $0.id == skill.id }) {
            wizardData.skills[index].level = level
        }
    }

    // MARK: - Education Management

    func addEducation() {
        wizardData.educationItems.append(EducationEntry())
    }

    func removeEducation(_ entry: EducationEntry) {
        wizardData.educationItems.removeAll { $0.id == entry.id }
    }

    // MARK: - Experience Management

    func addExperience() {
        wizardData.experienceItems.append(ExperienceEntry())
    }

    func removeExperience(_ entry: ExperienceEntry) {
        wizardData.experienceItems.removeAll { $0.id == entry.id }
    }

    // MARK: - Submit Resume

    func submitResume() {
        guard validateAllSteps() else {
            errorMessage = "Пожалуйста, заполните все обязательные поля"
            showError = true
            return
        }

        isSubmitting = true
        errorMessage = nil

        Task {
            do {
                // 🐞 Bug fix: Add educations from profile, but prevent duplicates
                let selectedProfileEducations = educationsFromProfile.filter { selectedEducationsFromProfile.contains($0.id) }

                print("\n📚 === EDUCATION DEBUG ===")
                print("ℹ️ User selected \(selectedProfileEducations.count) education(s) from profile:")
                for edu in selectedProfileEducations {
                    print("  - \(edu.name) (\(edu.year ?? 0)) | org: \(edu.organization ?? "nil") | result: \(edu.result ?? "nil")")
                }
                print("ℹ️ Already in wizardData: \(wizardData.educationItems.count) education(s)")
                for (index, edu) in wizardData.educationItems.enumerated() {
                    print("  [\(index)] \(edu.institutionName) (\(edu.graduationYear ?? 0)) | faculty: \(edu.faculty) | spec: \(edu.specialization)")
                }

                // Add selected profile educations to wizardData
                // BUT: check for duplicates by name+year to avoid sending same education twice
                for profileEducation in selectedProfileEducations {
                    // Check if already exists in wizardData (by name AND year)
                    let isDuplicate = wizardData.educationItems.contains { existing in
                        existing.institutionName.lowercased() == profileEducation.name.lowercased() &&
                        existing.graduationYear == profileEducation.year
                    }

                    if isDuplicate {
                        print("⚠️ Skipping duplicate: \(profileEducation.name) (\(profileEducation.year ?? 0))")
                        continue
                    }

                    // Add to wizardData with full data (not just ID)
                    var entry = EducationEntry()
                    entry.existingEducationId = profileEducation.id  // Track source (still sent to API with IDs for linking)
                    entry.institutionName = profileEducation.name
                    entry.institutionId = profileEducation.nameId
                    entry.faculty = profileEducation.organization ?? ""
                    entry.facultyId = profileEducation.organizationId
                    entry.specialization = profileEducation.result ?? ""
                    entry.specializationId = profileEducation.resultId
                    entry.graduationYear = profileEducation.year
                    entry.educationLevel = profileEducation.educationLevel  // Copy education level from profile

                    wizardData.educationItems.append(entry)
                    print("✅ Added from profile: \(entry.institutionName) (\(entry.graduationYear ?? 0)) | level: \(entry.educationLevel?.name ?? "nil") | faculty: \(entry.faculty) | spec: \(entry.specialization)")
                }

                print("📊 Total education items to send: \(wizardData.educationItems.count)")

                // Count how many are from profile vs new
                let fromProfile = wizardData.educationItems.filter { $0.existingEducationId != nil }.count
                let newEducations = wizardData.educationItems.filter { $0.existingEducationId == nil }.count

                print("   - From profile (will be SENT with IDs for linking): \(fromProfile)")
                print("   - New educations (will be SENT): \(newEducations)")
                print("======================\n")

                if fromProfile > 0 {
                    print("ℹ️ NOTE: Education from profile will be sent WITH original HH.ru IDs")
                    print("ℹ️ HH.ru will use these IDs to link to existing records (no duplicates)")
                }

                let resumeData = wizardData.toAPIFormat()

                print("📦 Submitting resume with data:")
                if let jsonData = try? JSONSerialization.data(withJSONObject: resumeData, options: .prettyPrinted),
                   let jsonString = String(data: jsonData, encoding: .utf8) {
                    print(jsonString)
                }

                let response = try await apiService.createResume(data: resumeData)
                print("✅ Resume created successfully with ID: \(response.id)")

                // ℹ️ Skill levels feature disabled
                // Skills are sent as simple strings without level information
                // Users can set levels manually on hh.ru after resume creation

                // ✅ Use /resumes/{id}/conditions endpoint to check if ready to publish
                // This endpoint is specifically designed for publish validation
                print("📋 Checking resume conditions via /resumes/{id}/conditions...")
                let conditions = try await apiService.getResumeConditions(resumeId: response.id)

                print("📋 Resume conditions:")
                print("  - Ready to publish: \(conditions.isReadyToPublish)")
                if let incompleteFields = conditions.requiredFields {
                    print("  - Required fields: \(incompleteFields)")
                }
                let incomplete = conditions.incompleteRequiredFields()
                if !incomplete.isEmpty {
                    print("  - Incomplete required fields: \(incomplete)")
                }

                // Only publish if conditions say it's ready
                if conditions.isReadyToPublish {
                    print("📤 Publishing resume...")
                    try await apiService.publishResume(resumeId: response.id)
                    print("✅ Resume published successfully")

                    self.createdResumeId = response.id
                    self.isCompleted = true
                    self.isSubmitting = false
                } else {
                    // Resume not ready - show detailed error with missing fields
                    let missingFields = conditions.incompleteRequiredFields()
                    let fieldNames = missingFields.map { translateFieldName($0) }.joined(separator: "\n• ")

                    self.isSubmitting = false
                    self.errorMessage = """
                    Резюме создано, но не может быть опубликовано.

                    Не заполнены обязательные поля:
                    • \(fieldNames)

                    Пожалуйста, заполните эти поля через сайт HeadHunter.
                    """
                    self.showError = true
                    print("⚠️ Resume not ready to publish. Missing fields: \(missingFields)")
                }
            } catch {
                self.isSubmitting = false
                self.errorMessage = "Не удалось создать резюме: \(error.localizedDescription)"
                self.showError = true
                print("❌ Failed to create resume: \(error)")
            }
        }
    }

    private func validateAllSteps() -> Bool {
        // Check required fields per HH.ru API documentation
        // ✅ professional_roles is OPTIONAL - title (position text) is what matters
        let hasPosition = !wizardData.position.trimmingCharacters(in: .whitespaces).isEmpty
        let hasName = !wizardData.firstName.isEmpty && !wizardData.lastName.isEmpty
        let hasArea = wizardData.selectedArea != nil
        let hasContact = !wizardData.phone.isEmpty || !wizardData.email.isEmpty
        let hasCitizenship = !wizardData.citizenships.isEmpty
        // Check if has selected education from profile OR valid manual education
        let hasSelectedFromProfile = !selectedEducationsFromProfile.isEmpty
        let hasValidManualEducation = !wizardData.educationItems.isEmpty &&
                                     wizardData.educationItems.allSatisfy { $0.isValid || $0.isExistingEducation }
        let hasValidEducation = hasSelectedFromProfile || hasValidManualEducation

        print("📋 Validation check:")
        print("  - Position (title): \(hasPosition ? "✅" : "❌") [\(wizardData.position)]")
        print("  - Professional Role (optional): \(wizardData.selectedProfessionalRole != nil ? "✅" : "➖")")
        print("  - Name: \(hasName ? "✅" : "❌")")
        print("  - Area: \(hasArea ? "✅" : "❌")")
        print("  - Contact: \(hasContact ? "✅" : "❌")")
        print("  - Citizenship: \(hasCitizenship ? "✅" : "❌") [\(wizardData.citizenships.count) selected]")
        print("  - Education: \(hasValidEducation ? "✅" : "❌") [\(wizardData.educationItems.count) items]")

        return hasPosition && hasName && hasArea && hasContact && hasCitizenship && hasValidEducation
    }

    // MARK: - Reset

    func reset() {
        currentStep = .profession
        wizardData = ResumeWizardData()
        isCompleted = false
        createdResumeId = nil
        errorMessage = nil
        showError = false
    }

    // MARK: - HH Field Name Translation

    /// Translate HH API field names to human-readable Russian
    private func translateFieldName(_ field: String) -> String {
        let translations: [String: String] = [
            "position": "Желаемая должность",
            "specialization": "Специализация",
            "professional_roles": "Профессиональные роли",
            "experience": "Опыт работы",
            "employment": "Занятость",
            "schedule": "График работы",
            "skills": "Навыки",
            "skill_set": "Навыки",
            "salary": "Желаемая зарплата",
            "education": "Образование",
            "contact": "Контактные данные",
            "area": "Город проживания",
            "citizenship": "Гражданство",
            "work_ticket": "Разрешение на работу",
            "travel_time": "Время в пути",
            "driver_license_types": "Категории прав",
            "has_vehicle": "Наличие автомобиля",
            "language": "Знание языков",
            "certificate": "Сертификаты",
            "recommendation": "Рекомендации",
            "portfolio": "Портфолио",
            "site": "Сайты/профили"
        ]

        return translations[field] ?? field
    }

    // MARK: - Skill Recommendations

    var recommendedSkills: [String] {
        // Return skills based on selected profession
        guard let role = wizardData.selectedProfessionalRole else {
            return defaultSkills
        }

        let roleName = role.name.lowercased()

        if roleName.contains("программист") || roleName.contains("разработчик") || roleName.contains("developer") {
            return ["Python", "JavaScript", "SQL", "Git", "Docker", "REST API", "Linux", "Agile"]
        } else if roleName.contains("аналитик") || roleName.contains("analyst") {
            return ["SQL", "Excel", "Python", "Power BI", "Tableau", "Анализ данных", "Статистика"]
        } else if roleName.contains("дизайнер") || roleName.contains("designer") {
            return ["Figma", "Adobe Photoshop", "Adobe Illustrator", "UI/UX", "Sketch", "Прототипирование"]
        } else if roleName.contains("менеджер") || roleName.contains("manager") {
            return ["Управление проектами", "Переговоры", "MS Office", "CRM", "Планирование", "Лидерство"]
        } else if roleName.contains("маркетолог") || roleName.contains("marketing") {
            return ["SMM", "SEO", "Google Analytics", "Контент-маркетинг", "Email-маркетинг", "CRM"]
        } else if roleName.contains("продажи") || roleName.contains("sales") {
            return ["Переговоры", "CRM", "Активные продажи", "Работа с возражениями", "B2B", "Cold calling"]
        }

        return defaultSkills
    }

    private var defaultSkills: [String] {
        ["MS Office", "Коммуникабельность", "Работа в команде", "Английский язык", "Организованность"]
    }
}
