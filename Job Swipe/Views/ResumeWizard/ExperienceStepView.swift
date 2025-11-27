//
//  ExperienceStepView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 24.11.2025.
//

import SwiftUI

struct ExperienceStepView: View {
    @ObservedObject var viewModel: ResumeWizardViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            // Header
            VStack(alignment: .leading, spacing: 8) {
                Text("Опыт работы")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("Расскажите о вашем профессиональном опыте")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            // No experience toggle
            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: Binding(
                    get: { !viewModel.wizardData.hasExperience },
                    set: { viewModel.wizardData.hasExperience = !$0 }
                )) {
                    HStack {
                        Image(systemName: "briefcase")
                            .foregroundColor(.orange)
                        Text("У меня нет опыта работы")
                            .font(.body)
                    }
                }
                .toggleStyle(SwitchToggleStyle(tint: .orange))
                .padding()
                .background(Color(.systemBackground))
                .cornerRadius(12)
            }

            if viewModel.wizardData.hasExperience {
                Divider()

                // Experience entries
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("Места работы")
                            .font(.headline)

                        Spacer()

                        Button {
                            viewModel.addExperience()
                        } label: {
                            HStack {
                                Image(systemName: "plus")
                                Text("Добавить")
                            }
                            .font(.subheadline)
                            .foregroundColor(.blue)
                        }
                    }

                    if viewModel.wizardData.experienceItems.isEmpty {
                        emptyExperienceView
                    } else {
                        ForEach($viewModel.wizardData.experienceItems) { $experience in
                            experienceEntryCard(experience: $experience)
                        }
                    }
                }

                // Recommendations section
                if let role = viewModel.wizardData.selectedProfessionalRole {
                    Divider()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Рекомендации для профессии \"\(role.name)\"")
                            .font(.headline)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Примеры обязанностей:")
                                .font(.subheadline)
                                .foregroundColor(.secondary)

                            ForEach(responsibilityExamples(for: role.name), id: \.self) { example in
                                HStack(alignment: .top) {
                                    Image(systemName: "checkmark.circle")
                                        .foregroundColor(.green)
                                        .font(.caption)
                                    Text(example)
                                        .font(.caption)
                                        .foregroundColor(.primary)
                                }
                            }
                        }
                        .padding()
                        .background(Color.blue.opacity(0.05))
                        .cornerRadius(12)
                    }
                }
            }

            // Info note
            Text("Опыт работы не является обязательным полем")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    // MARK: - Subviews

    private var emptyExperienceView: some View {
        VStack(spacing: 16) {
            Image(systemName: "briefcase")
                .font(.system(size: 40))
                .foregroundColor(.gray)

            Text("Нет добавленного опыта")
                .font(.subheadline)
                .foregroundColor(.secondary)

            Button {
                viewModel.addExperience()
            } label: {
                HStack {
                    Image(systemName: "plus.circle.fill")
                    Text("Добавить место работы")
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

    private func experienceEntryCard(experience: Binding<ExperienceEntry>) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Место работы")
                    .font(.subheadline)
                    .fontWeight(.medium)

                Spacer()

                Button {
                    viewModel.removeExperience(experience.wrappedValue)
                } label: {
                    Image(systemName: "trash")
                        .foregroundColor(.red)
                }
            }

            VStack(spacing: 12) {
                formField(title: "Компания", text: experience.companyName, placeholder: "ООО «Компания»")
                formField(title: "Должность", text: experience.position, placeholder: "Менеджер")

                // Date range
                VStack(alignment: .leading, spacing: 8) {
                    Text("Период работы")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    HStack {
                        VStack(alignment: .leading) {
                            Text("Начало")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            DatePicker(
                                "",
                                selection: experience.startDate,
                                in: ...Date(),
                                displayedComponents: .date
                            )
                            .datePickerStyle(.compact)
                            .labelsHidden()
                            .environment(\.locale, Locale(identifier: "ru_RU"))
                        }

                        Spacer()

                        if !experience.isCurrentJob.wrappedValue {
                            VStack(alignment: .leading) {
                                Text("Окончание")
                                    .font(.caption)
                                    .foregroundColor(.secondary)

                                DatePicker(
                                    "",
                                    selection: Binding(
                                        get: { experience.endDate.wrappedValue ?? Date() },
                                        set: { experience.endDate.wrappedValue = $0 }
                                    ),
                                    in: experience.startDate.wrappedValue...Date(),
                                    displayedComponents: .date
                                )
                                .datePickerStyle(.compact)
                                .labelsHidden()
                                .environment(\.locale, Locale(identifier: "ru_RU"))
                            }
                        }
                    }

                    Toggle(isOn: experience.isCurrentJob) {
                        Text("Работаю сейчас")
                            .font(.subheadline)
                    }
                    .toggleStyle(SwitchToggleStyle(tint: .green))
                }

                // Description
                VStack(alignment: .leading, spacing: 4) {
                    Text("Обязанности и достижения")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    TextEditor(text: experience.description)
                        .frame(minHeight: 100)
                        .padding(8)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                        )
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

    private func formField(title: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline)
                .foregroundColor(.secondary)

            TextField(placeholder, text: text)
                .textFieldStyle(.roundedBorder)
        }
    }

    // MARK: - Helpers

    private func responsibilityExamples(for roleName: String) -> [String] {
        let lowercased = roleName.lowercased()

        if lowercased.contains("программист") || lowercased.contains("разработчик") {
            return [
                "Разработка и поддержка веб-приложений",
                "Написание чистого, тестируемого кода",
                "Code review и менторство junior разработчиков",
                "Участие в планировании спринтов и оценке задач"
            ]
        } else if lowercased.contains("аналитик") {
            return [
                "Сбор и анализ бизнес-требований",
                "Подготовка технической документации",
                "Взаимодействие со стейкхолдерами",
                "Формирование отчетности и дашбордов"
            ]
        } else if lowercased.contains("менеджер") {
            return [
                "Управление командой и распределение задач",
                "Контроль сроков и качества выполнения проектов",
                "Ведение переговоров с клиентами и партнерами",
                "Подготовка отчетности для руководства"
            ]
        } else if lowercased.contains("дизайнер") {
            return [
                "Разработка UI/UX дизайна",
                "Создание прототипов и макетов",
                "Подготовка дизайн-системы и гайдлайнов",
                "Взаимодействие с разработчиками"
            ]
        } else if lowercased.contains("маркетолог") {
            return [
                "Разработка маркетинговой стратегии",
                "Ведение рекламных кампаний",
                "Анализ эффективности маркетинговых активностей",
                "Работа с контентом и SMM"
            ]
        }

        return [
            "Выполнение должностных обязанностей",
            "Взаимодействие с коллегами и клиентами",
            "Достижение поставленных KPI",
            "Участие в развитии компании"
        ]
    }
}

#Preview {
    ExperienceStepView(viewModel: ResumeWizardViewModel())
}
