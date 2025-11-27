//
//  PersonalDataStepView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 24.11.2025.
//

import SwiftUI

struct PersonalDataStepView: View {
    @ObservedObject var viewModel: ResumeWizardViewModel
    @State private var showAreaPicker = false
    @State private var showCitizenshipPicker = false

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            // Header
            VStack(alignment: .leading, spacing: 8) {
                Text("Личные данные")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("Укажите основную информацию о себе")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            // Personal info section
            VStack(alignment: .leading, spacing: 16) {
                Text("ФИО")
                    .font(.headline)

                VStack(spacing: 12) {
                    formField(title: "Фамилия *", text: $viewModel.wizardData.lastName, placeholder: "Иванов")
                    formField(title: "Имя *", text: $viewModel.wizardData.firstName, placeholder: "Иван")
                    formField(title: "Отчество", text: $viewModel.wizardData.middleName, placeholder: "Иванович")
                }
            }

            Divider()

            // Gender selection
            VStack(alignment: .leading, spacing: 12) {
                Text("Пол")
                    .font(.headline)

                HStack(spacing: 12) {
                    ForEach(Gender.allCases) { gender in
                        Button {
                            viewModel.wizardData.gender = gender
                        } label: {
                            HStack {
                                Image(systemName: gender == .male ? "person.fill" : "person.fill")
                                Text(gender.displayName)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(viewModel.wizardData.gender == gender ? Color.blue : Color(.systemBackground))
                            .foregroundColor(viewModel.wizardData.gender == gender ? .white : .primary)
                            .cornerRadius(12)
                        }
                    }
                }
            }

            Divider()

            // Birth date
            VStack(alignment: .leading, spacing: 12) {
                Text("Дата рождения")
                    .font(.headline)

                DatePicker(
                    "Дата рождения",
                    selection: $viewModel.wizardData.birthDate,
                    in: ...Date(),
                    displayedComponents: .date
                )
                .datePickerStyle(.compact)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "ru_RU"))
            }

            Divider()

            // Contact info section
            VStack(alignment: .leading, spacing: 16) {
                Text("Контактная информация")
                    .font(.headline)

                VStack(spacing: 12) {
                    // City/Area
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Город проживания *")
                            .font(.subheadline)
                            .foregroundColor(.secondary)

                        Button {
                            showAreaPicker = true
                        } label: {
                            HStack {
                                Text(viewModel.wizardData.selectedArea?.name ?? "Выберите город")
                                    .foregroundColor(viewModel.wizardData.selectedArea != nil ? .primary : .gray)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundColor(.gray)
                            }
                            .padding()
                            .background(Color(.systemBackground))
                            .cornerRadius(8)
                        }
                    }

                    formField(
                        title: "Телефон *",
                        text: $viewModel.wizardData.phone,
                        placeholder: "+7 (999) 123-45-67",
                        keyboardType: .phonePad
                    )

                    formField(
                        title: "Email *",
                        text: $viewModel.wizardData.email,
                        placeholder: "email@example.com",
                        keyboardType: .emailAddress
                    )

                    Text("* Укажите хотя бы один контакт")
                        .font(.caption)
                        .foregroundColor(.orange)
                }
            }

            Divider()

            // Citizenship (up to 3)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Гражданство *")
                        .font(.headline)
                    Spacer()
                    if !viewModel.wizardData.citizenships.isEmpty {
                        Text("\(viewModel.wizardData.citizenships.count)/3")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                if viewModel.wizardData.citizenships.isEmpty {
                    Button {
                        showCitizenshipPicker = true
                    } label: {
                        HStack {
                            Text("Выберите гражданство")
                                .foregroundColor(.gray)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundColor(.gray)
                        }
                        .padding()
                        .background(Color(.systemBackground))
                        .cornerRadius(8)
                    }
                } else {
                    VStack(spacing: 8) {
                        ForEach(viewModel.wizardData.citizenships) { citizenship in
                            HStack {
                                Text(citizenship.name)
                                    .foregroundColor(.primary)
                                Spacer()
                                Button {
                                    removeCitizenship(citizenship)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding()
                            .background(Color(.systemBackground))
                            .cornerRadius(8)
                        }

                        if viewModel.wizardData.citizenships.count < 3 {
                            Button {
                                showCitizenshipPicker = true
                            } label: {
                                HStack {
                                    Image(systemName: "plus.circle.fill")
                                        .foregroundColor(.green)
                                    Text("Добавить еще")
                                        .foregroundColor(.green)
                                    Spacer()
                                }
                                .padding()
                                .background(Color(.systemBackground))
                                .cornerRadius(8)
                            }
                        }
                    }
                }
            }

            // Required fields note
            Text("* Обязательные поля")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .sheet(isPresented: $showAreaPicker) {
            areaPicker
        }
        .sheet(isPresented: $showCitizenshipPicker) {
            citizenshipPicker
        }
    }

    // MARK: - Helpers

    private func removeCitizenship(_ citizenship: CitizenshipItem) {
        viewModel.wizardData.citizenships.removeAll { $0.id == citizenship.id }
    }

    // MARK: - Form Field

    private func formField(
        title: String,
        text: Binding<String>,
        placeholder: String,
        keyboardType: UIKeyboardType = .default
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline)
                .foregroundColor(.secondary)

            TextField(placeholder, text: text)
                .textFieldStyle(.roundedBorder)
                .keyboardType(keyboardType)
                .autocorrectionDisabled()
        }
    }

    // MARK: - Area Picker

    private var areaPicker: some View {
        NavigationView {
            VStack {
                // Search
                TextField("Поиск города", text: $viewModel.areaSearchText)
                    .textFieldStyle(.roundedBorder)
                    .padding()

                // Areas list
                List(viewModel.filterAreas(searchText: viewModel.areaSearchText)) { area in
                    Button {
                        viewModel.wizardData.selectedArea = area
                        viewModel.areaSearchText = ""
                        showAreaPicker = false
                    } label: {
                        HStack {
                            Text(area.name)
                                .foregroundColor(.primary)
                            Spacer()
                            if viewModel.wizardData.selectedArea?.id == area.id {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.green)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Выберите город")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Готово") {
                        showAreaPicker = false
                    }
                }
            }
        }
    }

    // MARK: - Citizenship Picker

    private var citizenshipPicker: some View {
        NavigationView {
            List(viewModel.citizenships) { citizenship in
                Button {
                    toggleCitizenship(citizenship)
                } label: {
                    HStack {
                        Text(citizenship.name)
                            .foregroundColor(.primary)
                        Spacer()
                        if viewModel.wizardData.citizenships.contains(where: { $0.id == citizenship.id }) {
                            Image(systemName: "checkmark")
                                .foregroundColor(.green)
                        }
                    }
                }
                .disabled(
                    viewModel.wizardData.citizenships.count >= 3 &&
                    !viewModel.wizardData.citizenships.contains(where: { $0.id == citizenship.id })
                )
                .opacity(
                    viewModel.wizardData.citizenships.count >= 3 &&
                    !viewModel.wizardData.citizenships.contains(where: { $0.id == citizenship.id })
                    ? 0.5 : 1.0
                )
            }
            .navigationTitle("Гражданство")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !viewModel.wizardData.citizenships.isEmpty {
                        Text("\(viewModel.wizardData.citizenships.count)/3")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Готово") {
                        showCitizenshipPicker = false
                    }
                }
            }
        }
    }

    private func toggleCitizenship(_ citizenship: CitizenshipItem) {
        if let index = viewModel.wizardData.citizenships.firstIndex(where: { $0.id == citizenship.id }) {
            // Already selected - remove it
            viewModel.wizardData.citizenships.remove(at: index)
        } else {
            // Not selected - add it (if under limit)
            if viewModel.wizardData.citizenships.count < 3 {
                viewModel.wizardData.citizenships.append(citizenship)
            }
        }
    }
}

#Preview {
    PersonalDataStepView(viewModel: ResumeWizardViewModel())
}
