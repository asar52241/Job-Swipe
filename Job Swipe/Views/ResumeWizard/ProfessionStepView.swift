//
//  ProfessionStepView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 24.11.2025.
//

import SwiftUI

struct ProfessionStepView: View {
    @ObservedObject var viewModel: ResumeWizardViewModel
    @State private var showSpecializationSheet = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Content with scroll
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Header with improved hierarchy
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Кем вы хотите работать?")
                            .font(.system(size: 24, weight: .semibold))

                        Text("Выберите профессиональную роль из списка")
                            .font(.system(size: 16))
                            .foregroundColor(.secondary)
                    }

                    // Search field with improved hierarchy
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Желаемая должность")
                            .font(.system(size: 16))

                        TextField("Например: Программист, Менеджер...", text: $viewModel.professionSearchText)
                            .textFieldStyle(.roundedBorder)
                            .autocorrectionDisabled()
                    }

                    // Selected profession display - show for ANY profession (not only from list)
                    if !viewModel.wizardData.position.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Выбранная профессия")
                                .font(.system(size: 16, weight: .medium))

                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    // Show either selected role name OR custom text
                                    Text(displayProfessionName)
                                        .font(.body)
                                        .fontWeight(.medium)

                                    // Show selected specializations (if any)
                                    if !viewModel.wizardData.selectedSpecializations.isEmpty {
                                        let specNames = viewModel.wizardData.selectedSpecializations
                                            .map { $0.name }
                                            .joined(separator: ", ")
                                        Text(specNames)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    } else if viewModel.wizardData.isOtherSpecializationSelected {
                                        Text("Другое")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }

                                Spacer()

                                // Delete button with proper hit area (44x44pt minimum)
                                Button {
                                    clearProfessionSelection()
                                } label: {
                                    Image(systemName: "trash.fill")
                                        .font(.system(size: 16))
                                        .foregroundColor(.secondary)
                                        .frame(width: 44, height: 44) // iOS standard tappable area
                                        .contentShape(Rectangle())
                                }
                            }
                            .padding()
                            .background(Color.green.opacity(0.1))
                            .cornerRadius(12)
                        }
                    }

                    // Search results with increased tappable area
                    if !viewModel.professionSearchText.isEmpty && viewModel.wizardData.selectedProfessionalRole == nil {
                        let filtered = viewModel.filterProfessionalRoles(searchText: viewModel.professionSearchText)

                        if !filtered.isEmpty {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(filtered) { role in
                                    Button {
                                        selectRoleAndAdvance(role)
                                    } label: {
                                        HStack {
                                            Text(role.name)
                                                .font(.body)
                                                .foregroundColor(.primary)
                                            Spacer()
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 14))
                                                .foregroundColor(.gray)
                                        }
                                        .frame(minHeight: 52) // Increased tappable area
                                        .padding(.horizontal, 16)
                                        .background(Color(.systemBackground))
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                }
                            }
                            .background(Color(.systemBackground))
                            .cornerRadius(8)
                        }
                    }
                }
                .padding()
            }
        }
        .sheet(isPresented: $showSpecializationSheet) {
            specializationSheet
        }
    }

    // MARK: - Subviews

    private var specializationSheet: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Уточните специализацию")
                    .font(.headline)
                    .padding(.horizontal)

                if let role = viewModel.wizardData.selectedProfessionalRole,
                   let subRoles = role.roles {
                    List(subRoles) { subRole in
                        Button {
                            viewModel.wizardData.selectedSpecialization = SpecializationItem(
                                id: subRole.id,
                                name: subRole.name
                            )
                            showSpecializationSheet = false

                            // Auto-transition to next step after selecting specialization
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                withAnimation {
                                    viewModel.nextStep()
                                }
                            }
                        } label: {
                            HStack {
                                Text(subRole.name)
                                    .foregroundColor(.primary)
                                Spacer()
                                if viewModel.wizardData.selectedSpecialization?.id == subRole.id {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.green)
                                }
                            }
                            .frame(minHeight: 48) // Increased tappable area
                            .contentShape(Rectangle())
                        }
                    }
                } else {
                    Text("Нет доступных специализаций")
                        .foregroundColor(.secondary)
                        .padding()
                }

                Spacer()
            }
            .navigationTitle("Специализация")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Готово") {
                        showSpecializationSheet = false

                        // Auto-transition to next step when user closes sheet without selecting
                        // (if they already have a professional role selected)
                        if viewModel.wizardData.selectedProfessionalRole != nil {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                withAnimation {
                                    viewModel.nextStep()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    /// Display name for selected profession (either from list or custom text)
    private var displayProfessionName: String {
        if let role = viewModel.wizardData.selectedProfessionalRole {
            return role.name
        } else {
            return viewModel.wizardData.position
        }
    }

    /// Clear all profession-related selections
    private func clearProfessionSelection() {
        viewModel.wizardData.position = ""
        viewModel.wizardData.selectedProfessionalRole = nil
        viewModel.wizardData.selectedSpecialization = nil
        viewModel.wizardData.selectedSpecializations = []
        viewModel.wizardData.isOtherSpecializationSelected = false
        viewModel.professionSearchText = ""
    }

    private func selectRoleAndAdvance(_ role: ProfessionalRoleItem) {
        viewModel.wizardData.selectedProfessionalRole = role
        viewModel.wizardData.position = role.name
        viewModel.professionSearchText = ""

        // ✅ HH.ru behavior: When user selects a specific role,
        // go directly to next step (skip specialization screen)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation {
                viewModel.nextStep()
            }
        }
    }
}

#Preview {
    ProfessionStepView(viewModel: ResumeWizardViewModel())
}
