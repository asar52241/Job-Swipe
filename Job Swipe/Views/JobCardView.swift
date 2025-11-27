//
//  JobCardView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import SwiftUI

struct JobCardView: View {
    let job: Job
    let onSwipe: ((SwipeAction) -> Void)?
    let externalSwipeTrigger: SwipeAction?
    let isInteractive: Bool
    let onTap: (() -> Void)?

    // Drag gesture state
    @State private var dragOffset = CGSize.zero
    @State private var isDragging = false

    // Swipe feedback
    @State private var showLikeIndicator = false
    @State private var showDislikeIndicator = false

    // Programmatic swipe support
    @State private var isProgrammaticallyAnimating = false

    // Persistence state
    private let dataPersistence = DataPersistence.shared

    // MARK: - Design System Colors

    /// Primary text color for main content (titles)
    private let textPrimary = Color.primary

    /// Secondary text color for less important content
    private let textSecondary = Color(UIColor.secondaryLabel)

    /// Tertiary text color for subtle information
    private let textTertiary = Color(UIColor.tertiaryLabel)

    /// Accent green for salary - vibrant but not acidic
    private let salaryGreen = Color(red: 0.2, green: 0.7, blue: 0.4)

    /// Icon gray for consistency across all icons
    private let iconGray = Color(UIColor.systemGray2)

    /// Card background - slightly warm white
    private let cardBackground = Color(UIColor.systemBackground)

    // MARK: - Chip Color Palette

    /// Chip color definitions (background + foreground)
    private struct ChipColorPair {
        let background: Color
        let foreground: Color
    }

    /// Blue chip colors - for work format tags
    private let chipBlue = ChipColorPair(
        background: Color(red: 0xEB/255, green: 0xF1/255, blue: 0xFD/255), // #EBF1FD
        foreground: Color(red: 0x3A/255, green: 0x74/255, blue: 0xE8/255)  // #3A74E8
    )

    /// Purple/Lavender chip colors - for requirement tags
    private let chipPurple = ChipColorPair(
        background: Color(red: 0xE8/255, green: 0xDF/255, blue: 0xFF/255), // #E8DFFF
        foreground: Color(red: 0x9A/255, green: 0x5B/255, blue: 0xFF/255)  // #9A5BFF
    )

    /// Gray chip colors - for neutral status tags
    private let chipGray = ChipColorPair(
        background: Color(red: 0xE2/255, green: 0xE2/255, blue: 0xE2/255), // #E2E2E2
        foreground: Color(red: 0x1A/255, green: 0x1A/255, blue: 0x1A/255)  // #1A1A1A
    )

    /// Green/Mint chip colors - reserved for future use
    private let chipGreen = ChipColorPair(
        background: Color(red: 0xD2/255, green: 0xF5/255, blue: 0xE3/255), // #D2F5E3
        foreground: Color(red: 0x15/255, green: 0xB9/255, blue: 0x6E/255)  // #15B96E
    )

    init(job: Job, onSwipe: ((SwipeAction) -> Void)? = nil, externalSwipeTrigger: SwipeAction? = nil, isInteractive: Bool = true, onTap: (() -> Void)? = nil) {
        self.job = job
        self.onSwipe = onSwipe
        self.externalSwipeTrigger = externalSwipeTrigger
        self.isInteractive = isInteractive
        self.onTap = onTap
    }

    var body: some View {
        cardContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(cardBackground)
            .cornerRadius(28)
            .shadow(color: .black.opacity(0.08), radius: 20, x: 0, y: 8)
            .shadow(color: .black.opacity(0.04), radius: 4, x: 0, y: 2)
            .offset(dragOffset)
            .rotationEffect(.degrees(Double(dragOffset.width / 20)))
            .scaleEffect(isDragging ? 1.05 : 1.0)
            .gesture(dragGesture)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isDragging)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isProgrammaticallyAnimating)
            .onChange(of: externalSwipeTrigger) { oldValue, newValue in
                if let action = newValue {
                    triggerProgrammaticSwipe(action)
                }
            }
            .onTapGesture {
                onTap?()
            }
    }

    // MARK: - Card Content

    private var cardContent: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 0) {
                // 1. Posted date (moved to top)
                postedDateRow

                // 2. Job Title
                titleBlock

                // 3. Company block (avatar + name + city)
                companyBlock

                // 4. Salary (key accent)
                salaryBlock

                // 6. Divider
                dividerBlock

                // 7. Description
                descriptionBlock

                // 8. Tags (including work format)
                tagsSection
                    .padding(.bottom, 4)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 12)

            swipeIndicatorsOverlay
        }
    }

    // MARK: - Posted Date Row (moved to top)

    @ViewBuilder
    private var postedDateRow: some View {
        if let postedDateString = job.postedDate,
           let postedDate = DateUtility.parseISODate(postedDateString) {
            HStack(spacing: 4) {
                Image(systemName: "clock")
                    .font(.system(size: 12))
                    .foregroundColor(textTertiary)
                Text(DateUtility.relativeTimeString(from: postedDate))
                    .font(.system(size: 13))
                    .foregroundColor(textTertiary)
                Spacer()
            }
            .padding(.bottom, 10)
        }
    }

    // MARK: - Title Block

    private var titleBlock: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(smartTruncatedTitle)
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(textPrimary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer()

            swipeHistoryIndicator
        }
        .padding(.bottom, 10)
    }

    // MARK: - Company Block (Avatar + Name + City + Metro)

    private var companyBlock: some View {
        HStack(spacing: 12) {
            // Circular company avatar
            companyAvatar

            // Company name, city and metro
            VStack(alignment: .leading, spacing: 2) {
                // Company name + verified badge (inline)
                HStack(spacing: 4) {
                    Text(job.company)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundColor(textSecondary)
                        .lineLimit(1)

                    if job.trusted == true {
                        VerifiedBadge()
                    }
                }

                // City + Metro under company name
                locationWithMetroView
            }
        }
        .padding(.bottom, 12)
    }

    /// Location with optional metro station: "Москва • м. Павелецкая"
    private var locationWithMetroView: some View {
        HStack(spacing: 0) {
            Text(job.location)
                .font(.system(size: 14))
                .foregroundColor(textTertiary)

            if let metro = job.metro, !metro.isEmpty {
                Text(" • ")
                    .font(.system(size: 14))
                    .foregroundColor(textTertiary)

                Image(systemName: "tram.fill")
                    .font(.system(size: 11))
                    .foregroundColor(textTertiary)

                Text(" \(metro)")
                    .font(.system(size: 14))
                    .foregroundColor(textTertiary)
            }
        }
        .lineLimit(1)
    }

    private var companyAvatar: some View {
        Group {
            if let logoUrl = job.companyLogo, let url = URL(string: logoUrl) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    case .failure:
                        companyAvatarPlaceholder
                    case .empty:
                        companyAvatarPlaceholder
                            .overlay(
                                ProgressView()
                                    .scaleEffect(0.6)
                            )
                    @unknown default:
                        companyAvatarPlaceholder
                    }
                }
            } else {
                companyAvatarPlaceholder
            }
        }
        .frame(width: 50, height: 50) // increased from 44 to 50 (+13%)
        .clipShape(Circle())
        .overlay(
            Circle()
                .stroke(Color(UIColor.systemGray5), lineWidth: 1)
        )
    }

    private var companyAvatarPlaceholder: some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [Color(UIColor.systemGray4), Color(UIColor.systemGray5)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                Image(systemName: "building.2.fill")
                    .font(.system(size: 20)) // increased from 18
                    .foregroundColor(Color(UIColor.systemGray2))
            )
    }


    // MARK: - Salary Block

    private var salaryBlock: some View {
        HStack(spacing: 8) {
            Image(systemName: "banknote.fill")
                .font(.system(size: 18)) // +2pt for emphasis
                .foregroundColor(salaryGreen)
            Text(job.salary)
                .font(.system(size: 18, weight: .bold)) // +2pt for emphasis
                .foregroundColor(salaryGreen)
        }
        .padding(.bottom, 12)
    }

    // MARK: - Divider Block

    private var dividerBlock: some View {
        Rectangle()
            .fill(Color(UIColor.separator).opacity(0.5)) // lighter divider
            .frame(height: 1)
            .padding(.bottom, 12)
    }

    // MARK: - Description Block

    /// Darker text color for description
    private let textDescription = Color(red: 0.1, green: 0.1, blue: 0.1) // ~#1A1A1A

    private var descriptionBlock: some View {
        Text(job.description)
            .font(.system(size: 16)) // increased +1pt
            .foregroundColor(textDescription)
            .lineSpacing(4) // ~130-145% line height
            .lineLimit(2)
            .padding(.bottom, 12)
    }

    // MARK: - Drag Gesture

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                guard isInteractive && !isProgrammaticallyAnimating else { return }
                dragOffset = value.translation
                isDragging = true
                updateSwipeIndicators()
            }
            .onEnded { value in
                guard isInteractive && !isProgrammaticallyAnimating else { return }
                handleDragEnd(translation: value.translation, velocity: value.velocity)
            }
    }
    
    // MARK: - Smart Title Truncation

    /// Intelligently truncates long titles, preferring to cut before parentheses
    private var smartTruncatedTitle: String {
        let title = job.title
        let maxLength = 60 // Approximate max chars for 2 lines

        guard title.count > maxLength else { return title }

        // Try to cut before parentheses if present
        if let parenIndex = title.firstIndex(of: "(") {
            let beforeParen = String(title[..<parenIndex]).trimmingCharacters(in: .whitespaces)
            if beforeParen.count >= 15 { // Only if meaningful content before paren
                return beforeParen
            }
        }

        // Otherwise, cut by word boundary
        let words = title.split(separator: " ")
        var result = ""
        for word in words {
            let testResult = result.isEmpty ? String(word) : result + " " + String(word)
            if testResult.count > maxLength - 1 {
                break
            }
            result = testResult
        }

        return result.isEmpty ? String(title.prefix(maxLength - 1)) + "..." : result + "..."
    }

    // MARK: - Work Format Helpers

    /// Check if work format info is available
    private var hasWorkFormat: Bool {
        job.workFormat != nil || job.workScheduleByDays != nil || job.schedule != nil
    }

    /// Returns appropriate SF Symbol for work format
    private var workFormatIcon: String {
        guard let format = job.workFormat?.lowercased() else {
            return "building.2.fill"
        }

        if format.contains("удален") || format.contains("remote") {
            return "house.fill"
        } else if format.contains("гибрид") || format.contains("hybrid") || format.contains("гибкий") {
            return "arrow.triangle.2.circlepath"
        } else {
            return "building.2.fill"
        }
    }

    /// Builds work format string like "Офис • 5/2"
    private var workFormatString: String {
        var parts: [String] = []

        if let workFormat = job.workFormat {
            parts.append(workFormat)
        }

        if let schedule = job.workScheduleByDays {
            parts.append(schedule)
        }

        return parts.joined(separator: " • ")
    }

    // MARK: - Tags Section (Two Labeled Groups)

    @ViewBuilder
    private var tagsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Group 1: Work Format with header
            workFormatTagsGroup

            // Group 2: Requirements with header
            requirementsTagsGroup
        }
    }

    /// Group 1: "Формат работы:" + tags
    @ViewBuilder
    private var workFormatTagsGroup: some View {
        let hasWorkFormatTags = job.employmentType != nil || job.workScheduleByDays != nil || job.schedule != nil || job.workFormat != nil

        if hasWorkFormatTags {
            VStack(alignment: .leading, spacing: 6) {
                // Section header
                Text("Формат работы:")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(textSecondary)

                // Tags row
                FlowLayout(spacing: 6) {
                    // Employment type (Полная занятость)
                    if let employmentType = job.employmentType {
                        tagView(text: employmentType, icon: "briefcase.fill", colorPair: chipBlue)
                    }

                    // Work schedule by days (5/2, 2/2)
                    if let workSchedule = job.workScheduleByDays {
                        tagView(text: workSchedule, icon: "calendar", colorPair: chipBlue)
                    }

                    // Day schedule (Полный день, Сменный график)
                    if let schedule = job.schedule {
                        tagView(text: schedule, icon: "clock.fill", colorPair: chipBlue)
                    }

                    // Work format (На месте работодателя, Гибрид, Удалёнка)
                    if let workFormat = job.workFormat {
                        tagView(text: workFormat, icon: workFormatIcon, colorPair: chipBlue)
                    }
                }
            }
        }
    }

    /// Group 2: "Требования:" + tags
    @ViewBuilder
    private var requirementsTagsGroup: some View {
        let hasRequirementsTags = job.experience != nil || isNewJob

        if hasRequirementsTags {
            VStack(alignment: .leading, spacing: 6) {
                // Section header
                Text("Требования:")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(textSecondary)

                // Tags row
                FlowLayout(spacing: 6) {
                    // Experience requirement
                    if let experience = job.experience {
                        tagView(text: experience, icon: "star.fill", colorPair: chipPurple)
                    }

                    // "New" badge for jobs posted within 48 hours
                    if isNewJob {
                        tagView(text: "Новая", icon: "sparkles", colorPair: chipPurple)
                    }
                }
            }
        }
    }

    /// Check if job is new (posted within 48 hours)
    private var isNewJob: Bool {
        guard let postedDateString = job.postedDate,
              let postedDate = DateUtility.parseISODate(postedDateString) else {
            return false
        }
        return DateUtility.isNewJob(postedDate)
    }

    /// Creates a pill-style tag with custom chip colors
    private func tagView(text: String, icon: String, colorPair: ChipColorPair) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 11))
            Text(text)
                .font(.system(size: 13, weight: .medium))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(colorPair.background)
        .foregroundColor(colorPair.foreground)
        .cornerRadius(8)
    }

    // MARK: - Swipe History Indicator

    @ViewBuilder
    private var swipeHistoryIndicator: some View {
        if let lastAction = dataPersistence.getLastSwipeAction(for: job.id) {
            VStack(spacing: 2) {
                Image(systemName: lastAction == .like ? "heart.fill" : "xmark")
                    .font(.system(size: 12))
                    .foregroundColor(lastAction == .like ? salaryGreen : .red)

                Text("Seen")
                    .font(.system(size: 9))
                    .foregroundColor(textTertiary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(Color(UIColor.systemGray6))
            .cornerRadius(8)
            .transition(.opacity.combined(with: .scale))
        }
    }
    
    // MARK: - Swipe Indicators Overlay
    
    @ViewBuilder
    private var swipeIndicatorsOverlay: some View {
        ZStack {
            // Like indicator (right side)
            HStack {
                Spacer()
                VStack {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 50))
                        .foregroundColor(.green)
                    Text("LIKE")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.green)
                }
                .opacity(showLikeIndicator ? 1.0 : 0.0)
                .scaleEffect(showLikeIndicator ? 1.2 : 0.8)
                .padding(.trailing, 30)
            }
            
            // Dislike indicator (left side)
            HStack {
                VStack {
                    Image(systemName: "xmark")
                        .font(.system(size: 50))
                        .foregroundColor(.red)
                    Text("PASS")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.red)
                }
                .opacity(showDislikeIndicator ? 1.0 : 0.0)
                .scaleEffect(showDislikeIndicator ? 1.2 : 0.8)
                .padding(.leading, 30)
                Spacer()
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func updateSwipeIndicators() {
        let threshold: CGFloat = 50
        
        withAnimation(.easeInOut(duration: 0.2)) {
            showLikeIndicator = dragOffset.width > threshold
            showDislikeIndicator = dragOffset.width < -threshold
        }
    }
    
    private func handleDragEnd(translation: CGSize, velocity: CGSize) {
        // Check if swipe meets threshold for action
        let swipeAction = evaluateSwipe(translation: translation, velocity: velocity)
        
        if let action = swipeAction {
            // Trigger swipe action
            triggerSwipeAnimation(action: action)
            onSwipe?(action)
        } else {
            // Return to center
            resetCardPosition()
        }
    }
    
    private func evaluateSwipe(translation: CGSize, velocity: CGSize) -> SwipeAction? {
        let swipeThreshold: CGFloat = 100
        let velocityThreshold: CGFloat = 300
        
        let horizontalMovement = abs(translation.width)
        let horizontalVelocity = abs(velocity.width)
        
        // Check if swipe meets threshold criteria
        guard horizontalMovement > swipeThreshold || horizontalVelocity > velocityThreshold else {
            return nil
        }
        
        // Determine swipe direction
        return translation.width > 0 ? .like : .dislike
    }
    
    private func triggerSwipeAnimation(action: SwipeAction) {
        let exitOffset: CGFloat = action == .like ? 1000 : -1000
        
        withAnimation(.easeInOut(duration: 0.3)) {
            dragOffset = CGSize(width: exitOffset, height: dragOffset.height)
            isDragging = false
            showLikeIndicator = false
            showDislikeIndicator = false
        }
    }
    
    private func resetCardPosition() {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            dragOffset = .zero
            isDragging = false
            showLikeIndicator = false
            showDislikeIndicator = false
        }
    }
    
    // MARK: - Programmatic Swipe Methods
    
    private func triggerProgrammaticSwipe(_ action: SwipeAction) {
        guard !isProgrammaticallyAnimating && !isDragging else { return }
        
        isProgrammaticallyAnimating = true
        
        // Show appropriate indicator
        withAnimation(.easeInOut(duration: 0.1)) {
            if action == .like {
                showLikeIndicator = true
            } else if action == .dislike {
                showDislikeIndicator = true
            }
        }
        
        // Animate card off screen using same curve as gesture-triggered exit
        let exitOffsetX: CGFloat = action == .like ? 1000 : -1000
        let exitOffsetY: CGFloat = dragOffset.height // preserve any minor vertical displacement
        
        withAnimation(.easeInOut(duration: 0.3)) {
            dragOffset = CGSize(width: exitOffsetX, height: exitOffsetY)
            isDragging = false
        }
        
        // Reset state after animation completes
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            isProgrammaticallyAnimating = false
            dragOffset = .zero
            showLikeIndicator = false
            showDislikeIndicator = false
        }
    }
}

// MARK: - Verified Badge (Telegram/Twitter style)

/// A small blue badge with white checkmark, shown for trusted companies
struct VerifiedBadge: View {
    /// Telegram Blue color
    private let telegramBlue = Color(red: 0.2, green: 0.565, blue: 0.925) // #3390EC

    var body: some View {
        ZStack {
            Circle()
                .fill(telegramBlue)
                .frame(width: 14, height: 14)

            Image(systemName: "checkmark")
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(.white)
        }
    }
}

// MARK: - FlowLayout for Tags

/// A layout that arranges views in a flowing manner, wrapping to the next line when needed
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = arrangeSubviews(proposal: proposal, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrangeSubviews(proposal: proposal, subviews: subviews)

        for (index, position) in result.positions.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y),
                proposal: ProposedViewSize(result.sizes[index])
            )
        }
    }

    private func arrangeSubviews(proposal: ProposedViewSize, subviews: Subviews) -> (positions: [CGPoint], sizes: [CGSize], size: CGSize) {
        let maxWidth = proposal.width ?? .infinity
        var positions: [CGPoint] = []
        var sizes: [CGSize] = []
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0
        var totalHeight: CGFloat = 0
        var totalWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            sizes.append(size)

            if currentX + size.width > maxWidth && currentX > 0 {
                // Move to next line
                currentX = 0
                currentY += lineHeight + spacing
                lineHeight = 0
            }

            positions.append(CGPoint(x: currentX, y: currentY))
            lineHeight = max(lineHeight, size.height)
            currentX += size.width + spacing
            totalWidth = max(totalWidth, currentX - spacing)
        }

        totalHeight = currentY + lineHeight

        return (positions, sizes, CGSize(width: totalWidth, height: totalHeight))
    }
}

#Preview {
    JobCardView(job: Job(
        id: "preview-001",
        title: "Руководитель проекта (Центр управления проектами при Правительстве РФ)",
        company: "Группа компаний Экзон",
        location: "Москва",
        salary: "до 370 000 руб. на руки",
        description: "Требования: высшее экономическое образование, опыт от 5 лет в управлении проектами, знание методологий Agile и Waterfall.",
        companyDescription: "Группа компаний Экзон - ведущая организация в сфере аналитики.",
        requirements: ["Высшее образование", "Опыт от 5 лет"],
        responsibilities: ["Управление проектами", "Координация команд"],
        companyLogo: "https://img.hhcdn.ru/employer-logo/6192030.png",
        employmentType: "Полная занятость",
        experience: "От 3 до 6 лет",
        postedDate: ISO8601DateFormatter().string(from: Date().addingTimeInterval(-3600 * 3)),
        schedule: "Полный день",
        workFormat: "На месте работодателя",
        workScheduleByDays: "5/2",
        metro: "Павелецкая"
    )) { action in
        print("Swiped: \(action)")
    }
    .frame(width: 350, height: 450)
    .padding()
} 