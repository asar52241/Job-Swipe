//
//  ResumeWizardView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 24.11.2025.
//

import SwiftUI

struct ResumeWizardView: View {
    @StateObject private var viewModel = ResumeWizardViewModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                // Background
                Color(red: 246/255, green: 246/255, blue: 246/255)
                    .ignoresSafeArea()

                if viewModel.isLoading {
                    loadingView
                } else if viewModel.isCompleted {
                    successView
                } else {
                    VStack(spacing: 0) {
                        // Progress bar
                        progressHeader

                        // Step content
                        stepContent
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing),
                                removal: .move(edge: .leading)
                            ))

                        // Navigation buttons
                        navigationButtons
                    }
                }
            }
            .navigationTitle("Создание резюме")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true) // Hide system back button
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Отмена") {
                        dismiss()
                    }
                }
            }
            .alert("Ошибка", isPresented: $viewModel.showError) {
                Button("OK") {
                    viewModel.showError = false
                }
            } message: {
                if let error = viewModel.errorMessage {
                    Text(error)
                }
            }
            .task {
                await viewModel.loadInitialData()
            }
            .onAppear {
                // Disable swipe-to-go-back gesture
                // Note: In SwiftUI with NavigationStack, we need to disable interactive pop gesture
                // This is handled via UIKit interop
                disableSwipeBack()
            }
            .sheet(isPresented: $viewModel.showSpecializationScreen) {
                specializationScreen
            }
        }
    }

    // Disable swipe back gesture
    private func disableSwipeBack() {
        // Access the underlying UINavigationController
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first,
              let rootViewController = window.rootViewController else {
            return
        }

        // Find the navigation controller
        func findNavigationController(in viewController: UIViewController) -> UINavigationController? {
            if let nav = viewController as? UINavigationController {
                return nav
            }
            for child in viewController.children {
                if let nav = findNavigationController(in: child) {
                    return nav
                }
            }
            if let presented = viewController.presentedViewController {
                return findNavigationController(in: presented)
            }
            return nil
        }

        if let navigationController = findNavigationController(in: rootViewController) {
            navigationController.interactivePopGestureRecognizer?.isEnabled = false
        }
    }

    // MARK: - Subviews

    private var progressHeader: some View {
        VStack(spacing: 12) {
            // Step indicators
            HStack(spacing: 8) {
                ForEach(ResumeWizardStep.allCases, id: \.rawValue) { step in
                    stepIndicator(for: step)
                }
            }
            .padding(.horizontal)

            // Current step title
            Text("Шаг \(viewModel.currentStep.stepNumber) из \(ResumeWizardStep.totalSteps): \(viewModel.currentStep.title)")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 16)
        .background(Color(.systemBackground))
    }

    private func stepIndicator(for step: ResumeWizardStep) -> some View {
        let isCompleted = step.rawValue < viewModel.currentStep.rawValue
        let isCurrent = step == viewModel.currentStep

        return VStack(spacing: 4) {
            Circle()
                .fill(isCompleted ? Color.green : (isCurrent ? Color.blue : Color.gray.opacity(0.3)))
                .frame(width: 24, height: 24)
                .overlay {
                    if isCompleted {
                        Image(systemName: "checkmark")
                            .font(.caption.bold())
                            .foregroundColor(.white)
                    } else {
                        Text("\(step.stepNumber)")
                            .font(.caption.bold())
                            .foregroundColor(isCurrent ? .white : .gray)
                    }
                }

            if isCurrent {
                Text(step.title)
                    .font(.caption2)
                    .foregroundColor(.blue)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var stepContent: some View {
        ScrollView {
            VStack(spacing: 20) {
                switch viewModel.currentStep {
                case .profession:
                    ProfessionStepView(viewModel: viewModel)

                case .personalData:
                    PersonalDataStepView(viewModel: viewModel)

                case .education:
                    EducationStepView(viewModel: viewModel)

                case .skills:
                    SkillsStepView(viewModel: viewModel)

                case .experience:
                    ExperienceStepView(viewModel: viewModel)
                }
            }
            .padding()
        }
    }

    private var navigationButtons: some View {
        HStack(spacing: 16) {
            if viewModel.canGoPrevious {
                Button {
                    withAnimation {
                        viewModel.previousStep()
                    }
                } label: {
                    HStack {
                        Image(systemName: "chevron.left")
                        Text("Назад")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.secondary.opacity(0.2))
                    .foregroundColor(.primary)
                    .cornerRadius(12)
                }
            }

            Button {
                withAnimation {
                    viewModel.nextStep()
                }
            } label: {
                HStack {
                    Text(viewModel.isLastStep ? "Создать резюме" : "Продолжить")
                    if !viewModel.isLastStep {
                        Image(systemName: "chevron.right")
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(viewModel.canGoNext ? Color.blue : Color.gray)
                .foregroundColor(.white)
                .cornerRadius(12)
            }
            .disabled(!viewModel.canGoNext || viewModel.isSubmitting)
        }
        .padding()
        .background(Color(.systemBackground))
    }

    private var loadingView: some View {
        VStack(spacing: 20) {
            ProgressView()
                .scaleEffect(1.5)

            Text("Загрузка данных...")
                .font(.headline)
                .foregroundColor(.secondary)
        }
    }

    private var successView: some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 80))
                .foregroundColor(.green)

            Text("Резюме создано!")
                .font(.title)
                .fontWeight(.bold)

            Text("Ваше резюме успешно создано и добавлено в HeadHunter")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Button {
                dismiss()
            } label: {
                Text("Готово")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            .padding(.horizontal, 40)
        }
    }

    // MARK: - Specialization Screen

    private var specializationScreen: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header with position
                VStack(alignment: .leading, spacing: 8) {
                    Text("Вы выбрали:")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Text(viewModel.wizardData.position)
                        .font(.title3)
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                .padding(.vertical, 12)
                .background(Color(.systemBackground))

                // Search field
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.gray)
                    TextField("Поиск специальности", text: $viewModel.specializationSearchText)
                        .autocorrectionDisabled()
                }
                .padding(12)
                .background(Color(.systemGray6))
                .cornerRadius(10)
                .padding(.horizontal)
                .padding(.vertical, 8)

                // Selection counter
                if viewModel.hasAnySpecializationSelected {
                    let count = viewModel.wizardData.selectedSpecializations.count + (viewModel.wizardData.isOtherSpecializationSelected ? 1 : 0)
                    Text("Выбрано: \(count) из 5")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                }

                // Categories list
                List {
                    ForEach(viewModel.filteredProfessionalRoles()) { category in
                        if let roles = category.roles {
                            Section(header: Text(category.name)) {
                                ForEach(roles) { role in
                                    Button {
                                        viewModel.toggleSpecialization(role)
                                    } label: {
                                        HStack {
                                            Text(role.name)
                                                .foregroundColor(.primary)
                                            Spacer()
                                            if viewModel.isSpecializationSelected(role) {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .foregroundColor(.blue)
                                            } else if viewModel.wizardData.selectedSpecializations.count >= 5 {
                                                Image(systemName: "circle")
                                                    .foregroundColor(.gray.opacity(0.3))
                                            } else {
                                                Image(systemName: "circle")
                                                    .foregroundColor(.gray)
                                            }
                                        }
                                        .contentShape(Rectangle())
                                    }
                                    .disabled(viewModel.wizardData.selectedSpecializations.count >= 5 && !viewModel.isSpecializationSelected(role))
                                }
                            }
                        }
                    }

                    // "Other" option (checkbox only, no text field)
                    Section {
                        Button {
                            viewModel.toggleOtherSpecialization()
                        } label: {
                            HStack {
                                Text("Другое")
                                    .foregroundColor(.primary)
                                Spacer()
                                if viewModel.wizardData.isOtherSpecializationSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.blue)
                                } else {
                                    Image(systemName: "circle")
                                        .foregroundColor(.gray)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
            .navigationTitle("Уточните специальность")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Назад") {
                        // Just close the sheet, stay on Profession step
                        viewModel.showSpecializationScreen = false
                    }
                }

                // Show "Save and Continue" button only if something is selected
                if viewModel.hasAnySpecializationSelected {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Сохранить и продолжить") {
                            viewModel.finishSpecializationSelection()
                        }
                        .fontWeight(.semibold)
                    }
                }
            }
        }
    }
}

#Preview {
    ResumeWizardView()
}
