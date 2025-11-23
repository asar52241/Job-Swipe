//
//  VacancyDetailFullScreen.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import SwiftUI

struct VacancyDetailFullScreen: View {
    let job: Job
    let isFavorited: Bool
    let onDislike: () -> Void
    let onLike: () -> Void
    let onFavorite: () -> Void
    let onDismiss: () -> Void
    let isFromHistory: Bool // NEW: Track if opened from history
    let onRemoveFromHistory: (() -> Void)? // NEW: Callback to remove deleted job

    @State private var dragOffset: CGSize = .zero
    @State private var isDragging: Bool = false
    @State private var fullJobDetails: Job?
    @State private var isLoadingDetails: Bool = false
    @State private var loadError: String?
    @State private var isJobDeleted: Bool = false // NEW: Track if job is 404
    @State private var showNetworkError: Bool = false // NEW: Track network errors

    // Swipe down to dismiss threshold
    private let dismissThreshold: CGFloat = 120

    // Current job to display (either full details or original)
    private var displayedJob: Job {
        fullJobDetails ?? job
    }

    // NEW: Initializer with default values for backward compatibility
    init(
        job: Job,
        isFavorited: Bool,
        onDislike: @escaping () -> Void,
        onLike: @escaping () -> Void,
        onFavorite: @escaping () -> Void,
        onDismiss: @escaping () -> Void,
        isFromHistory: Bool = false,
        onRemoveFromHistory: (() -> Void)? = nil
    ) {
        self.job = job
        self.isFavorited = isFavorited
        self.onDislike = onDislike
        self.onLike = onLike
        self.onFavorite = onFavorite
        self.onDismiss = onDismiss
        self.isFromHistory = isFromHistory
        self.onRemoveFromHistory = onRemoveFromHistory
    }
    
    var body: some View {
        ZStack(alignment: .bottom) {
            // Full-screen background that blocks everything
            Color.black
                .ignoresSafeArea(.all)
            
            // Main content container
            ZStack {
                // Background for content
                Color(.systemBackground)
                    .ignoresSafeArea(.all)
                
                VStack(spacing: 0) {
                    // Content area with scrolling
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            // Top spacer to account for safe area + 44pt minimum
                            Spacer()
                                .frame(height: max(44, (UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.windows.first?.safeAreaInsets.top ?? 0) + 20))
                            
                            // Header section
                            VStack(alignment: .leading, spacing: 12) {
                                Text(displayedJob.title)
                                    .font(.system(size: 32, weight: .bold))
                                    .foregroundColor(.primary)
                                    .multilineTextAlignment(.leading)

                                Text(displayedJob.company)
                                    .font(.title2)
                                    .fontWeight(.medium)
                                    .foregroundColor(.secondary)

                                HStack(spacing: 16) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "location")
                                            .foregroundColor(.secondary)
                                        Text(displayedJob.location)
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                    }

                                    HStack(spacing: 6) {
                                        Image(systemName: "dollarsign.circle")
                                            .foregroundColor(.green)
                                        Text(displayedJob.salary)
                                            .font(.subheadline)
                                            .fontWeight(.medium)
                                            .foregroundColor(.green)
                                    }
                                }

                                // Work format row (office/remote, schedule)
                                if let workFormatString = buildWorkFormatString(for: displayedJob), !workFormatString.isEmpty {
                                    HStack(spacing: 6) {
                                        Image(systemName: workFormatIcon(for: displayedJob))
                                            .foregroundColor(.purple)
                                        Text(workFormatString)
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                    }
                                }

                                // Posting date with tooltip
                                if let postedDateString = displayedJob.postedDate,
                                   let postedDate = DateUtility.parseISODate(postedDateString) {
                                    HStack(spacing: 8) {
                                        // "New" badge for jobs posted within 48 hours
                                        if DateUtility.isNewJob(postedDate) {
                                            Text("Новая")
                                                .font(.caption2)
                                                .fontWeight(.semibold)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Color.green.opacity(0.15))
                                                .foregroundColor(.green)
                                                .cornerRadius(6)
                                        }

                                        // Relative time with calendar icon
                                        HStack(spacing: 4) {
                                            Image(systemName: "clock")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                            Text(DateUtility.relativeTimeString(from: postedDate))
                                                .font(.subheadline)
                                                .foregroundColor(.secondary)
                                        }
                                        .help(DateUtility.exactDateTimeString(from: postedDate))

                                        Spacer()
                                    }
                                }
                            }
                            .padding(.horizontal, 20)
                            
                            Divider()
                                .padding(.horizontal, 20)

                            // Error banner for deleted job (404)
                            if isJobDeleted {
                                VStack(spacing: 12) {
                                    HStack(spacing: 12) {
                                        Image(systemName: "exclamationmark.triangle.fill")
                                            .font(.title2)
                                            .foregroundColor(.orange)

                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("Вакансия больше не доступна")
                                                .font(.headline)
                                                .foregroundColor(.primary)
                                            Text("Эта вакансия была удалена или архивирована работодателем")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }

                                        Spacer()
                                    }

                                    if isFromHistory {
                                        Button(action: {
                                            onRemoveFromHistory?()
                                            onDismiss()
                                        }) {
                                            HStack {
                                                Image(systemName: "trash")
                                                Text("Удалить из истории")
                                            }
                                            .font(.subheadline.weight(.medium))
                                            .foregroundColor(.white)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 12)
                                            .background(Color.red)
                                            .cornerRadius(10)
                                        }
                                    }
                                }
                                .padding()
                                .background(Color.orange.opacity(0.1))
                                .cornerRadius(12)
                                .padding(.horizontal, 20)
                            }

                            // Loading indicator
                            if isLoadingDetails {
                                HStack {
                                    Spacer()
                                    VStack(spacing: 12) {
                                        ProgressView()
                                        Text("Загрузка полной информации...")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                }
                                .padding(.vertical, 40)
                            }

                            // Content sections
                            VStack(alignment: .leading, spacing: 24) {
                                // Requirements section
                                if !displayedJob.requirements.isEmpty {
                                    VStack(alignment: .leading, spacing: 16) {
                                        Text("Требования")
                                            .font(.headline)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.primary)

                                        VStack(alignment: .leading, spacing: 8) {
                                            ForEach(displayedJob.requirements, id: \.self) { requirement in
                                                HStack(alignment: .top, spacing: 10) {
                                                    Image(systemName: "checkmark.circle.fill")
                                                        .foregroundColor(.blue)
                                                        .font(.system(size: 14))

                                                    Text(requirement)
                                                        .font(.body)
                                                        .foregroundColor(.primary)
                                                        .fixedSize(horizontal: false, vertical: true)

                                                    Spacer()
                                                }
                                            }
                                        }
                                    }
                                }

                                // Responsibilities section
                                if !displayedJob.responsibilities.isEmpty {
                                    VStack(alignment: .leading, spacing: 16) {
                                        Text("Обязанности")
                                            .font(.headline)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.primary)

                                        VStack(alignment: .leading, spacing: 8) {
                                            ForEach(displayedJob.responsibilities, id: \.self) { responsibility in
                                                HStack(alignment: .top, spacing: 10) {
                                                    Image(systemName: "circle.fill")
                                                        .foregroundColor(.secondary)
                                                        .font(.system(size: 6))
                                                        .padding(.top, 6)

                                                    Text(responsibility)
                                                        .font(.body)
                                                        .foregroundColor(.primary)
                                                        .fixedSize(horizontal: false, vertical: true)

                                                    Spacer()
                                                }
                                            }
                                        }
                                    }
                                }

                                // Company description section
                                if !displayedJob.companyDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    VStack(alignment: .leading, spacing: 16) {
                                        Text("О компании")
                                            .font(.headline)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.primary)

                                        Text(displayedJob.companyDescription)
                                            .font(.body)
                                            .foregroundColor(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }

                                // Employment details
                                if let employmentType = displayedJob.employmentType, let experience = displayedJob.experience {
                                    VStack(alignment: .leading, spacing: 16) {
                                        Text("Детали вакансии")
                                            .font(.headline)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.primary)

                                        HStack(spacing: 12) {
                                            Label(employmentType, systemImage: "briefcase")
                                                .font(.caption)
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 6)
                                                .background(Color.blue.opacity(0.1))
                                                .foregroundColor(.blue)
                                                .cornerRadius(8)

                                            Label(experience, systemImage: "star")
                                                .font(.caption)
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 6)
                                                .background(Color.orange.opacity(0.1))
                                                .foregroundColor(.orange)
                                                .cornerRadius(8)

                                            Spacer()
                                        }
                                    }
                                }

                                // Error message if loading failed
                                if let error = loadError, !isJobDeleted {
                                    VStack(spacing: 12) {
                                        HStack(spacing: 12) {
                                            Image(systemName: "exclamationmark.triangle.fill")
                                                .font(.title2)
                                                .foregroundColor(.orange)

                                            VStack(alignment: .leading, spacing: 4) {
                                                Text("Не удалось загрузить полную информацию")
                                                    .font(.headline)
                                                    .foregroundColor(.primary)
                                                Text(error)
                                                    .font(.caption)
                                                    .foregroundColor(.secondary)
                                            }

                                            Spacer()
                                        }
                                    }
                                    .padding()
                                    .background(Color.orange.opacity(0.1))
                                    .cornerRadius(12)
                                }
                            }
                            .padding(.horizontal, 20)
                            
                            // Bottom spacer to account for action buttons
                            Spacer()
                                .frame(height: 120)
                        }
                    }
                    .scrollIndicators(.hidden)
                }
                
                // Drag handle at the top
                VStack {
                    HStack {
                        Spacer()
                        Capsule()
                            .fill(Color.secondary.opacity(0.4))
                            .frame(width: 40, height: 5)
                        Spacer()
                    }
                    .padding(.top, 12)
                    
                    Spacer()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .offset(y: dragOffset.height)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        // Only allow downward dragging
                        if value.translation.height > 0 {
                            dragOffset = CGSize(width: 0, height: value.translation.height)
                            isDragging = true
                        }
                    }
                    .onEnded { value in
                        let translation = value.translation.height
                        let velocity = value.velocity.height
                        
                        // Check if should dismiss based on threshold or velocity
                        if translation > dismissThreshold || velocity > 300 {
                            // Animate dismissal
                            withAnimation(.easeOut(duration: 0.3)) {
                                dragOffset = CGSize(width: 0, height: UIScreen.main.bounds.height)
                            }
                            
                            // Dismiss after animation
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                onDismiss()
                            }
                        } else {
                            // Return to original position
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                dragOffset = .zero
                                isDragging = false
                            }
                        }
                    }
            )
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isDragging)
            
            // Bottom action bar - Glassmorphism style
            GeometryReader { screenGeometry in
                VStack {
                    Spacer()

                    // Glassmorphism action panel
                    BottomButtonsView(
                        onLike: onLike,
                        onPass: onDislike,
                        onFavorite: onFavorite,
                        isFavorited: isFavorited,
                        onBack: onDismiss
                    )
                    .padding(.bottom, 12 + screenGeometry.safeAreaInsets.bottom)
                }
            }
        }
        .ignoresSafeArea(.all)
        .task {
            await loadFullJobDetails()
        }
        .alert("Нет подключения к интернету", isPresented: $showNetworkError) {
            Button("Закрыть") {
                onDismiss()
            }
        } message: {
            Text("Для просмотра вакансии требуется подключение к интернету. Проверьте соединение и попробуйте снова.")
        }
    }

    // MARK: - Load Full Job Details

    private func loadFullJobDetails() async {
        // Don't reload if we already have full details
        guard fullJobDetails == nil else { return }

        isLoadingDetails = true
        loadError = nil
        isJobDeleted = false
        showNetworkError = false

        do {
            let jobDetail = try await APIService.shared.getJobDetails(id: job.id)
            let fullJob = JobDataAdapter.shared.convertJobDetail(jobDetail)

            await MainActor.run {
                self.fullJobDetails = fullJob
                self.isLoadingDetails = false
            }
        } catch let error as APIError {
            await MainActor.run {
                self.isLoadingDetails = false

                switch error {
                case .notFound:
                    // Job is deleted/archived (404)
                    self.isJobDeleted = true
                    self.loadError = "Вакансия была удалена или архивирована"
                    print("❌ Job \(job.id) not found (404)")

                case .networkError:
                    // Network connection issue
                    self.showNetworkError = true
                    self.loadError = "Отсутствует подключение к интернету"
                    print("❌ Network error loading job \(job.id)")

                case .authenticationRequired, .authenticationFailed:
                    self.loadError = "Требуется повторная авторизация"
                    print("❌ Auth error loading job \(job.id)")

                case .rateLimitExceeded:
                    self.loadError = "Превышен лимит запросов. Попробуйте позже"
                    print("❌ Rate limit exceeded loading job \(job.id)")

                default:
                    self.loadError = error.localizedDescription
                    print("❌ API error loading job \(job.id): \(error)")
                }
            }
        } catch {
            await MainActor.run {
                self.loadError = error.localizedDescription
                self.isLoadingDetails = false
            }
            print("❌ Failed to load full job details: \(error)")
        }
    }

    // MARK: - Work Format Helpers

    /// Builds work format string like "Офис • 5/2 • Полный день"
    private func buildWorkFormatString(for job: Job) -> String? {
        var parts: [String] = []

        if let workFormat = job.workFormat {
            parts.append(workFormat)
        }

        if let schedule = job.workScheduleByDays {
            parts.append(schedule)
        }

        if let scheduleType = job.schedule {
            parts.append(scheduleType)
        }

        return parts.isEmpty ? nil : parts.joined(separator: " • ")
    }

    /// Returns appropriate SF Symbol for work format
    private func workFormatIcon(for job: Job) -> String {
        guard let format = job.workFormat?.lowercased() else {
            return "building.2"
        }

        if format.contains("удален") || format.contains("remote") {
            return "house"
        } else if format.contains("гибрид") || format.contains("hybrid") || format.contains("гибкий") {
            return "arrow.triangle.2.circlepath"
        } else {
            return "building.2"
        }
    }
}

#Preview {
    VacancyDetailFullScreen(
        job: Job(
            id: "preview-001",
            title: "Senior iOS Developer",
            company: "TechCorp Inc.",
            location: "San Francisco, CA",
            salary: "$120,000 - $160,000",
            description: "We're looking for a passionate iOS Developer to join our mobile team. You'll be responsible for developing cutting-edge iOS applications using SwiftUI and UIKit. This is a great opportunity to work with a talented team on exciting projects.",
            companyDescription: "TechCorp Inc. is a leading technology company with over 500 employees worldwide. We specialize in creating innovative mobile solutions and have been recognized as one of the best places to work in tech.",
            requirements: [
                "5+ years of iOS development experience",
                "Strong knowledge of Swift and SwiftUI",
                "Experience with RESTful APIs",
                "Knowledge of iOS design patterns (MVVM, MVC)",
                "Familiarity with Core Data and CloudKit"
            ],
            responsibilities: [
                "Develop and maintain iOS applications",
                "Collaborate with cross-functional teams",
                "Write clean, maintainable code",
                "Participate in code reviews",
                "Stay up-to-date with iOS development trends"
            ],
            employmentType: "Full-time",
            experience: "Senior Level"
        ),
        isFavorited: false,
        onDislike: { print("Disliked") },
        onLike: { print("Liked") },
        onFavorite: { print("Favorited") },
        onDismiss: { print("Dismissed") }
    )
}

