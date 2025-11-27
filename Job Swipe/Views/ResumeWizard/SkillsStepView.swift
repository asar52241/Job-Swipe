//
//  SkillsStepView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 24.11.2025.
//

import SwiftUI

struct SkillsStepView: View {
    @ObservedObject var viewModel: ResumeWizardViewModel
    @State private var showSkillLevelPicker: SkillEntry?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            // Header
            VStack(alignment: .leading, spacing: 8) {
                Text("Навыки")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("Добавьте ваши профессиональные навыки")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            // Skill search/add
            VStack(alignment: .leading, spacing: 12) {
                Text("Добавить навык")
                    .font(.headline)

                HStack {
                    TextField("Введите навык...", text: $viewModel.skillSearchText)
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()

                    Button {
                        viewModel.addSkill(viewModel.skillSearchText)
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundColor(.blue)
                    }
                    .disabled(viewModel.skillSearchText.isEmpty)
                }

                // Skill suggestions
                if !viewModel.skillSuggestions.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(viewModel.skillSuggestions) { suggestion in
                                Button {
                                    viewModel.addSkill(suggestion.text)
                                } label: {
                                    Text(suggestion.text)
                                        .font(.subheadline)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(Color.blue.opacity(0.1))
                                        .foregroundColor(.blue)
                                        .cornerRadius(16)
                                }
                            }
                        }
                    }
                }
            }

            Divider()

            // Recommended skills
            VStack(alignment: .leading, spacing: 12) {
                Text("Рекомендуемые навыки")
                    .font(.headline)

                Text("На основе выбранной профессии")
                    .font(.caption)
                    .foregroundColor(.secondary)

                FlowLayout(spacing: 8) {
                    ForEach(viewModel.recommendedSkills, id: \.self) { skill in
                        let isAdded = viewModel.wizardData.skills.contains { $0.name.lowercased() == skill.lowercased() }

                        Button {
                            if !isAdded {
                                viewModel.addSkill(skill)
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(skill)
                                if isAdded {
                                    Image(systemName: "checkmark")
                                }
                            }
                            .font(.subheadline)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(isAdded ? Color.green.opacity(0.2) : Color(.systemBackground))
                            .foregroundColor(isAdded ? .green : .primary)
                            .cornerRadius(16)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(isAdded ? Color.green : Color.gray.opacity(0.3), lineWidth: 1)
                            )
                        }
                        .disabled(isAdded)
                    }
                }
            }

            Divider()

            // Added skills with levels
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Ваши навыки")
                        .font(.headline)

                    Spacer()

                    Text("\(viewModel.wizardData.skills.count)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                if viewModel.wizardData.skills.isEmpty {
                    emptySkillsView
                } else {
                    ForEach(viewModel.wizardData.skills) { skill in
                        skillRow(skill)
                    }
                }
            }

            // Info note
            Text("Навыки не являются обязательным полем, но помогают работодателям найти вас")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .sheet(item: $showSkillLevelPicker) { skill in
            skillLevelPicker(for: skill)
        }
    }

    // MARK: - Subviews

    private var emptySkillsView: some View {
        VStack(spacing: 12) {
            Image(systemName: "star")
                .font(.system(size: 32))
                .foregroundColor(.gray)

            Text("Навыки не добавлены")
                .font(.subheadline)
                .foregroundColor(.secondary)

            Text("Добавьте навыки из рекомендаций или введите свои")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }

    private func skillRow(_ skill: SkillEntry) -> some View {
        HStack {
            Text(skill.name)
                .font(.body)

            Spacer()

            Button {
                showSkillLevelPicker = skill
            } label: {
                HStack(spacing: 4) {
                    Text(skill.level.displayName)
                        .font(.caption)
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(levelColor(skill.level).opacity(0.2))
                .foregroundColor(levelColor(skill.level))
                .cornerRadius(12)
            }

            Button {
                viewModel.removeSkill(skill)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(.gray)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(8)
    }

    private func levelColor(_ level: SkillLevel) -> Color {
        switch level {
        case .basic: return .orange
        case .intermediate: return .blue
        case .advanced: return .green
        }
    }

    // MARK: - Skill Level Picker

    private func skillLevelPicker(for skill: SkillEntry) -> some View {
        NavigationView {
            List(SkillLevel.allCases) { level in
                Button {
                    viewModel.updateSkillLevel(skill, level: level)
                    showSkillLevelPicker = nil
                } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(level.displayName)
                                .foregroundColor(.primary)

                            Text(levelDescription(level))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        if skill.level == level {
                            Image(systemName: "checkmark")
                                .foregroundColor(.green)
                        }
                    }
                }
            }
            .navigationTitle("Уровень: \(skill.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Готово") {
                        showSkillLevelPicker = nil
                    }
                }
            }
        }
    }

    private func levelDescription(_ level: SkillLevel) -> String {
        switch level {
        case .basic:
            return "Базовые знания, небольшой опыт"
        case .intermediate:
            return "Уверенное владение, регулярное использование"
        case .advanced:
            return "Экспертный уровень, глубокие знания"
        }
    }
}

#Preview {
    SkillsStepView(viewModel: ResumeWizardViewModel())
}
