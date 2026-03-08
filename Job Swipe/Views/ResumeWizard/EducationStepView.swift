//
//  EducationStepView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 24.11.2025.
//  Updated by Claude Code on 28.11.2025 - Inline UI (no modals)
//

import SwiftUI

struct EducationStepView: View {
    @ObservedObject var viewModel: ResumeWizardViewModel
    @State private var expandedEducationId: UUID?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("Образование")
                        .font(.title2)
                        .fontWeight(.bold)

                    Text("Добавьте информацию о вашем образовании")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal)

                // Education from profile
                if !viewModel.educationsFromProfile.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Образование из профиля")
                            .font(.headline)
                            .padding(.horizontal)

                        ForEach(viewModel.educationsFromProfile) { education in
                            educationFromProfileCard(education: education)
                                .padding(.horizontal)
                        }
                    }

                    Divider()
                        .padding(.horizontal)
                }

                // Manually added education entries
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("Дополнительное образование")
                            .font(.headline)

                        Spacer()

                        Button {
                            addNewEducation()
                        } label: {
                            HStack {
                                Image(systemName: "plus")
                                Text("Добавить")
                            }
                            .font(.subheadline)
                            .foregroundColor(.blue)
                        }
                    }
                    .padding(.horizontal)

                    if viewModel.wizardData.educationItems.isEmpty {
                        emptyEducationView
                            .padding(.horizontal)
                    } else {
                        ForEach(Array(viewModel.wizardData.educationItems.enumerated()), id: \.element.id) { index, education in
                            educationEntryInlineCard(education: education, index: index)
                                .padding(.horizontal)
                        }
                    }
                }

                // Info note
                VStack(alignment: .leading, spacing: 4) {
                    Text("* Обязательные поля:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("  • Уровень образования")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("  • Учебное заведение")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("  • Год окончания")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal)
                .padding(.bottom, 20)
            }
        }
    }

    // MARK: - Add New Education

    private func addNewEducation() {
        let newEducation = EducationEntry()
        viewModel.wizardData.educationItems.append(newEducation)
        // Expand the newly added card
        withAnimation {
            expandedEducationId = newEducation.id
        }
    }

    // MARK: - Subviews

    private func educationFromProfileCard(education: EducationFromProfile) -> some View {
        let isSelected = viewModel.selectedEducationsFromProfile.contains(education.id)

        return Button {
            if isSelected {
                viewModel.selectedEducationsFromProfile.remove(education.id)
            } else {
                viewModel.selectedEducationsFromProfile.insert(education.id)
            }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundColor(isSelected ? .blue : .gray)

                VStack(alignment: .leading, spacing: 4) {
                    // Education level
                    if let level = education.educationLevel {
                        Text(level.name)
                            .font(.caption)
                            .foregroundColor(.blue)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.blue.opacity(0.1))
                            .cornerRadius(4)
                    }

                    Text(education.name)
                        .font(.body)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)

                    if let faculty = education.faculty {
                        Text(faculty)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    if let result = education.result {
                        Text(result)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    HStack {
                        if let year = education.year {
                            Text("Год окончания: \(year)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        if let form = education.form {
                            Text("• \(form)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Spacer()
            }
            .padding()
            .background(isSelected ? Color.blue.opacity(0.1) : Color(.systemBackground))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.blue : Color.gray.opacity(0.2), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }

    private var emptyEducationView: some View {
        VStack(spacing: 16) {
            Image(systemName: "graduationcap")
                .font(.system(size: 40))
                .foregroundColor(.gray)

            Text("Нет добавленного образования")
                .font(.subheadline)
                .foregroundColor(.secondary)

            Button {
                addNewEducation()
            } label: {
                HStack {
                    Image(systemName: "plus.circle.fill")
                    Text("Добавить образование")
                }
                .padding()
                .background(Color.blue.opacity(0.1))
                .foregroundColor(.blue)
                .cornerRadius(12)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }

    // MARK: - Inline Education Card

    private func educationEntryInlineCard(education: EducationEntry, index: Int) -> some View {
        let isExpanded = expandedEducationId == education.id

        return VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                // Education level badge (if set)
                if let level = education.educationLevel {
                    Text(level.name)
                        .font(.caption)
                        .foregroundColor(.blue)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(4)
                } else {
                    Text("Новое образование")
                        .font(.caption)
                        .foregroundColor(.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(4)
                }

                Spacer()

                // Expand/collapse button
                Button {
                    withAnimation {
                        if isExpanded {
                            expandedEducationId = nil
                        } else {
                            expandedEducationId = education.id
                        }
                    }
                } label: {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .foregroundColor(.blue)
                }

                // Delete button
                Button {
                    viewModel.removeEducation(education)
                    if expandedEducationId == education.id {
                        expandedEducationId = nil
                    }
                } label: {
                    Image(systemName: "trash")
                        .foregroundColor(.red)
                }
            }

            // Summary (when collapsed)
            if !isExpanded {
                VStack(alignment: .leading, spacing: 4) {
                    if !education.institutionName.isEmpty {
                        Text(education.institutionName)
                            .font(.body)
                            .fontWeight(.medium)
                    } else {
                        Text("Заполните данные об образовании")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .italic()
                    }

                    if let year = education.graduationYear {
                        Text("Год окончания: \(year)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }

            // Expanded form (inline)
            if isExpanded {
                InlineEducationForm(
                    viewModel: viewModel,
                    education: binding(for: education)
                )
            }

            // Validation indicator
            if !education.isValid {
                Label("Заполните все обязательные поля", systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundColor(.orange)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(education.isValid ? Color.gray.opacity(0.2) : Color.orange, lineWidth: 1)
        )
    }

    // Helper to get binding for specific education
    private func binding(for education: EducationEntry) -> Binding<EducationEntry> {
        guard let index = viewModel.wizardData.educationItems.firstIndex(where: { $0.id == education.id }) else {
            fatalError("Education not found")
        }
        return $viewModel.wizardData.educationItems[index]
    }
}

// MARK: - Inline Education Form

struct InlineEducationForm: View {
    @ObservedObject var viewModel: ResumeWizardViewModel
    @Binding var education: EducationEntry

    // Local state for autocomplete
    @State private var institutionSearchText: String = ""
    @State private var facultySearchText: String = ""
    @State private var specializationSearchText: String = ""

    @State private var institutionSuggestions: [EducationalInstitutionSuggestion] = []
    @State private var facultySuggestions: [FacultySuggestion] = []
    @State private var specializationSuggestions: [SpecializationSuggestion] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // 1. Education Level (always shown first)
            InlineDropdown(
                title: "Уровень образования",
                items: viewModel.educationLevels,
                selectedItem: education.educationLevel,
                isRequired: true,
                itemLabel: { $0.name },
                onSelect: { level in
                    education.educationLevel = level
                }
            )

            // 2. Institution (shown after level selected)
            if education.educationLevel != nil {
                InlineAutocomplete(
                    title: "Учебное заведение",
                    placeholder: "Начните вводить название...",
                    isRequired: true,
                    text: Binding(
                        get: { education.institutionName },
                        set: { education.institutionName = $0 }
                    ),
                    suggestions: institutionSuggestions,
                    suggestionLabel: { $0.text },
                    suggestionSubtitle: { $0.acronym ?? "" },
                    onTextChange: { text in
                        searchInstitutions(text)
                    },
                    onSelect: { suggestion in
                        education.institutionName = suggestion.text
                        education.institutionId = suggestion.id
                        // Clear dependent fields
                        education.faculty = ""
                        education.facultyId = nil
                        education.specialization = ""
                        education.specializationId = nil
                        facultySearchText = ""
                        specializationSearchText = ""
                    }
                )
            }

            // 3. Faculty (shown after institution selected)
            if !education.institutionName.isEmpty {
                InlineAutocomplete(
                    title: "Факультет",
                    placeholder: "Начните вводить название...",
                    isRequired: false,
                    text: Binding(
                        get: { education.faculty },
                        set: { education.faculty = $0 }
                    ),
                    suggestions: facultySuggestions,
                    suggestionLabel: { $0.text },
                    onTextChange: { text in
                        searchFaculties(text)
                    },
                    onSelect: { suggestion in
                        education.faculty = suggestion.text
                        education.facultyId = suggestion.id
                    }
                )
            }

            // 4. Specialization (shown after institution selected)
            if !education.institutionName.isEmpty {
                InlineAutocomplete(
                    title: "Специальность",
                    placeholder: "Начните вводить название...",
                    isRequired: false,
                    text: Binding(
                        get: { education.specialization },
                        set: { education.specialization = $0 }
                    ),
                    suggestions: specializationSuggestions,
                    suggestionLabel: { $0.text },
                    onTextChange: { text in
                        searchSpecializations(text)
                    },
                    onSelect: { suggestion in
                        education.specialization = suggestion.text
                        education.specializationId = suggestion.id
                    }
                )
            }

            // 5. Graduation Year (always shown if level selected)
            if education.educationLevel != nil {
                InlineDropdown(
                    title: "Год окончания",
                    items: (1970...Calendar.current.component(.year, from: Date()) + 6).reversed().map { YearItem(year: $0) },
                    selectedItem: education.graduationYear.map { YearItem(year: $0) },
                    isRequired: true,
                    itemLabel: { String($0.year) },
                    onSelect: { item in
                        education.graduationYear = item.year
                    }
                )
            }
        }
        .onAppear {
            // Initialize search text from education
            institutionSearchText = education.institutionName
            facultySearchText = education.faculty
            specializationSearchText = education.specialization
        }
    }

    // MARK: - Search Functions

    private func searchInstitutions(_ text: String) {
        guard text.count >= 2 else {
            institutionSuggestions = []
            return
        }

        Task {
            do {
                let suggestions = try await APIService.shared.getEducationalInstitutionSuggestions(text: text)
                await MainActor.run {
                    self.institutionSuggestions = suggestions
                }
            } catch {
                print("⚠️ Failed to fetch institution suggestions: \(error)")
            }
        }
    }

    private func searchFaculties(_ text: String) {
        guard text.count >= 2 else {
            facultySuggestions = []
            return
        }

        Task {
            do {
                let suggestions = try await APIService.shared.getFacultySuggestions(text: text)
                await MainActor.run {
                    self.facultySuggestions = suggestions
                }
            } catch {
                print("⚠️ Failed to fetch faculty suggestions: \(error)")
            }
        }
    }

    private func searchSpecializations(_ text: String) {
        guard text.count >= 2 else {
            specializationSuggestions = []
            return
        }

        Task {
            do {
                let suggestions = try await APIService.shared.getFieldOfStudySuggestions(
                    text: text,
                    institutionId: education.institutionId
                )
                await MainActor.run {
                    self.specializationSuggestions = suggestions
                }
            } catch {
                print("⚠️ Failed to fetch specialization suggestions: \(error)")
            }
        }
    }
}

// Helper struct for year dropdown
struct YearItem: Identifiable, Equatable {
    let year: Int
    var id: Int { year }
}

#Preview {
    EducationStepView(viewModel: ResumeWizardViewModel())
}
