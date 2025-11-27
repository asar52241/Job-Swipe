//
//  EducationStepView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 24.11.2025.
//

import SwiftUI

struct EducationStepView: View {
    @ObservedObject var viewModel: ResumeWizardViewModel
    @State private var showEducationLevelPicker = false

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            // Header
            VStack(alignment: .leading, spacing: 8) {
                Text("Образование")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("Укажите информацию о вашем образовании")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            // Education level
            VStack(alignment: .leading, spacing: 12) {
                Text("Уровень образования *")
                    .font(.headline)

                Button {
                    showEducationLevelPicker = true
                } label: {
                    HStack {
                        Text(viewModel.wizardData.educationLevel?.name ?? "Выберите уровень")
                            .foregroundColor(viewModel.wizardData.educationLevel != nil ? .primary : .gray)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundColor(.gray)
                    }
                    .padding()
                    .background(Color(.systemBackground))
                    .cornerRadius(8)
                }
            }

            // Education from profile
            if !viewModel.educationsFromProfile.isEmpty {
                Divider()

                VStack(alignment: .leading, spacing: 12) {
                    Text("Образование из профиля")
                        .font(.headline)

                    ForEach(viewModel.educationsFromProfile) { education in
                        educationFromProfileCard(education: education)
                    }
                }
            }

            Divider()

            // Education entries
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Дополнительное образование")
                        .font(.headline)

                    Spacer()

                    Button {
                        viewModel.addEducation()
                    } label: {
                        HStack {
                            Image(systemName: "plus")
                            Text("Добавить")
                        }
                        .font(.subheadline)
                        .foregroundColor(.blue)
                    }
                }

                if viewModel.wizardData.educationItems.isEmpty {
                    emptyEducationView
                } else {
                    ForEach($viewModel.wizardData.educationItems) { $education in
                        educationEntryCard(education: $education)
                    }
                }
            }

            // Info note
            VStack(alignment: .leading, spacing: 4) {
                Text("* Уровень образования обязателен")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("Места обучения можно не указывать")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .sheet(isPresented: $showEducationLevelPicker) {
            educationLevelPicker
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
                viewModel.addEducation()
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

    private func educationEntryCard(education: Binding<EducationEntry>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Учебное заведение")
                    .font(.subheadline)
                    .fontWeight(.medium)

                Spacer()

                Button {
                    viewModel.removeEducation(education.wrappedValue)
                } label: {
                    Image(systemName: "trash")
                        .foregroundColor(.red)
                }
            }

            VStack(spacing: 12) {
                TextField("Название ВУЗа/колледжа", text: education.institutionName)
                    .textFieldStyle(.roundedBorder)

                TextField("Факультет", text: education.faculty)
                    .textFieldStyle(.roundedBorder)

                TextField("Специальность", text: education.specialization)
                    .textFieldStyle(.roundedBorder)

                TextField("Город", text: education.city)
                    .textFieldStyle(.roundedBorder)

                HStack {
                    Text("Год окончания")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    Spacer()

                    Picker("Год", selection: Binding(
                        get: { education.graduationYear.wrappedValue ?? Calendar.current.component(.year, from: Date()) },
                        set: { education.graduationYear.wrappedValue = $0 }
                    )) {
                        ForEach((1970...Calendar.current.component(.year, from: Date()) + 6).reversed(), id: \.self) { year in
                            Text(String(year)).tag(year)
                        }
                    }
                    .pickerStyle(.menu)
                }
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.gray.opacity(0.2), lineWidth: 1)
        )
    }

    // MARK: - Education Level Picker

    private var educationLevelPicker: some View {
        NavigationView {
            List(viewModel.educationLevels) { level in
                Button {
                    viewModel.wizardData.educationLevel = level
                    showEducationLevelPicker = false
                } label: {
                    HStack {
                        Text(level.name)
                            .foregroundColor(.primary)
                        Spacer()
                        if viewModel.wizardData.educationLevel?.id == level.id {
                            Image(systemName: "checkmark")
                                .foregroundColor(.green)
                        }
                    }
                }
            }
            .navigationTitle("Уровень образования")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Готово") {
                        showEducationLevelPicker = false
                    }
                }
            }
        }
    }
}

#Preview {
    EducationStepView(viewModel: ResumeWizardViewModel())
}
