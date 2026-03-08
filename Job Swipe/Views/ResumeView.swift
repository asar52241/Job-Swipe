//
//  ResumeView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import SwiftUI

struct ResumeView: View {
    @StateObject private var resumeViewModel = ResumeViewModel()
    @EnvironmentObject private var oauthService: OAuthService
    @State private var showResumeWizard = false

    var body: some View {
        ZStack {
            // Background color
            Color(red: 246/255, green: 246/255, blue: 246/255)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                // Header
                VStack(spacing: 12) {
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 50))
                        .foregroundColor(.blue)

                    Text("Резюме")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)

                    if let selectedResume = resumeViewModel.selectedResume {
                        Text("Активное: \(selectedResume.title ?? "Без названия")")
                            .font(.caption)
                            .foregroundColor(.green)
                            .fontWeight(.medium)
                    } else if resumeViewModel.hasResumes {
                        Text("Резюме не выбрано")
                            .font(.caption)
                            .foregroundColor(.orange)
                    }
                }
                .padding(.top, 20)

                // Content
                if resumeViewModel.isLoading {
                    loadingView
                } else if !resumeViewModel.isAuthenticated {
                    notAuthenticatedView
                } else if resumeViewModel.hasResumes {
                    resumeListView
                } else {
                    emptyStateView
                }

                Spacer()
            }
            .padding()
        }
        .refreshable {
            resumeViewModel.refreshResumes()
        }
        .alert("Ошибка", isPresented: .constant(resumeViewModel.errorMessage != nil)) {
            Button("OK") {
                resumeViewModel.clearError()
            }
        } message: {
            if let errorMessage = resumeViewModel.errorMessage {
                Text(errorMessage)
            }
        }
        .fullScreenCover(isPresented: $showResumeWizard) {
            ResumeWizardView()
                .onDisappear {
                    // Refresh resumes after wizard closes
                    resumeViewModel.refreshResumes()
                }
        }
    }
    
    // MARK: - Subviews
    
    private var loadingView: some View {
        VStack(spacing: 20) {
            ProgressView()
                .scaleEffect(1.5)
            
            Text("Загрузка резюме...")
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var notAuthenticatedView: some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 60))
                .foregroundColor(.orange)
            
            Text("Не авторизован")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.primary)
            
            Text("Для просмотра резюме необходимо войти в аккаунт HeadHunter")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "doc.badge.plus")
                .font(.system(size: 60))
                .foregroundColor(.gray)

            Text("У вас пока нет резюме")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.primary)

            Text("Создайте резюме, чтобы получать подходящие вакансии")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Button {
                showResumeWizard = true
            } label: {
                HStack {
                    Image(systemName: "plus.circle.fill")
                    Text("Создать резюме")
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.blue)
                .foregroundColor(.white)
                .cornerRadius(12)
            }
            .padding(.horizontal)

            Button {
                resumeViewModel.refreshResumes()
            } label: {
                HStack {
                    Image(systemName: "arrow.clockwise")
                    Text("Обновить")
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.secondary.opacity(0.2))
                .foregroundColor(.primary)
                .cornerRadius(12)
            }
            .padding(.horizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var resumeListView: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                // Create new resume button
                Button {
                    showResumeWizard = true
                } label: {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                        Text("Создать новое резюме")
                            .fontWeight(.medium)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue.opacity(0.1))
                    .foregroundColor(.blue)
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.blue.opacity(0.3), lineWidth: 1)
                    )
                }

                ForEach(resumeViewModel.resumes) { resume in
                    ResumeCardView(
                        resume: resume,
                        isSelected: resumeViewModel.isSelected(resume),
                        onSelect: {
                            resumeViewModel.selectResume(resume)
                        }
                    )
                }
            }
            .padding(.horizontal)
        }
    }
}

// MARK: - Resume Card View

struct ResumeCardView: View {
    let resume: Resume
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header with title and status
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(resume.title ?? "Без названия")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    
                    Text(resume.statusText)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(statusColor.opacity(0.2))
                        .foregroundColor(statusColor)
                        .cornerRadius(8)
                }
                
                Spacer()
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.green)
                }
            }
            
            // Details
            VStack(alignment: .leading, spacing: 8) {
                if let area = resume.area {
                    HStack {
                        Image(systemName: "location")
                            .foregroundColor(.secondary)
                            .font(.caption)
                        
                        Text(area.name)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                
                if let experience = resume.experience {
                    HStack {
                        Image(systemName: "briefcase")
                            .foregroundColor(.secondary)
                            .font(.caption)
                        
                        Text(experience.name)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                
                if let totalExperience = resume.totalExperience {
                    HStack {
                        Image(systemName: "clock")
                            .foregroundColor(.secondary)
                            .font(.caption)
                        
                        Text(totalExperience.formattedExperience)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                
                HStack {
                    Image(systemName: "calendar")
                        .foregroundColor(.secondary)
                        .font(.caption)
                    
                    Text("Обновлено: \(resume.formattedUpdatedDate)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            
            // Action button
            if !isSelected {
                Button {
                    onSelect()
                } label: {
                    HStack {
                        Image(systemName: "checkmark.circle")
                        Text("Выбрать это резюме")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
            } else {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                    Text("Активное резюме")
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.green.opacity(0.2))
                .foregroundColor(.green)
                .cornerRadius(10)
            }
        }
        .padding()
        .background(Color(.systemBackground).opacity(0.8))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isSelected ? Color.green : Color.clear, lineWidth: 2)
        )
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
    }
    
    private var statusColor: Color {
        switch resume.status?.id {
        case "published":
            return .green
        case "blocked":
            return .red
        case "not_published":
            return .orange
        default:
            return .gray
        }
    }
}

// MARK: - Preview

#Preview {
    ResumeView()
        .environmentObject(OAuthService.shared)
} 