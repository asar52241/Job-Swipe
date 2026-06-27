//
//  JobCardView.swift
//  Job Swipe
//

import SwiftUI

struct JobCardView: View {
    let job: Job
    let onSwipe: ((SwipeAction) -> Void)?
    let externalSwipeTrigger: SwipeAction?
    let isInteractive: Bool
    let onTap: (() -> Void)?

    @State private var dragOffset = CGSize.zero
    @State private var isDragging = false
    @State private var showLikeIndicator = false
    @State private var showDislikeIndicator = false
    @State private var isProgrammaticallyAnimating = false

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
            .background(NeonTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: NeonTheme.cardRadius))
            .overlay(
                RoundedRectangle(cornerRadius: NeonTheme.cardRadius)
                    .stroke(NeonTheme.border, lineWidth: 1)
            )
            .offset(dragOffset)
            .rotationEffect(.degrees(Double(dragOffset.width / 20)))
            .scaleEffect(isDragging ? 1.03 : 1.0)
            .gesture(dragGesture)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isDragging)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isProgrammaticallyAnimating)
            .onChange(of: externalSwipeTrigger) { _, newValue in
                if let action = newValue { triggerProgrammaticSwipe(action) }
            }
            .onTapGesture { onTap?() }
    }

    // MARK: - Card Content

    private var cardContent: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 0) {
                salaryBanner
                cardBody
            }
            swipeIndicatorsOverlay
        }
    }

    // MARK: - Salary Banner (lime gradient top block)

    private var salaryBanner: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(
                stops: [
                    .init(color: Color(hex: "B7FF45"), location: 0),
                    .init(color: Color(hex: "A3FF12"), location: 0.46),
                    .init(color: Color(hex: "8BE800"), location: 1)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Diagonal white sheen
            LinearGradient(
                colors: [Color.white.opacity(0.35), Color.white.opacity(0)],
                startPoint: .topTrailing,
                endPoint: .center
            )

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(salaryNoteLabel)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(NeonTheme.accentText.opacity(0.62))
                            .kerning(1.5)
                            .textCase(.uppercase)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(job.salary)
                                .font(.system(size: 34, weight: .heavy))
                                .foregroundColor(NeonTheme.accentText)
                                .kerning(-1.2)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            if hasSalary {
                                Text("/мес")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(NeonTheme.accentText.opacity(0.55))
                                    .fixedSize()
                            }
                        }
                    }
                    Spacer()
                    if isNewJob {
                        Text("NEW")
                            .font(.system(size: 11, weight: .heavy))
                            .kerning(0.6)
                            .foregroundColor(.white)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(NeonTheme.accentText)
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 18)
        }
        .frame(height: 92)
    }

    /// A real salary range is shown vs. a "по договорённости" placeholder.
    private var hasSalary: Bool {
        let s = job.salary.lowercased()
        return !(s.isEmpty
            || s.contains("договор")
            || s.contains("не указан"))
    }

    private var salaryNoteLabel: String {
        if job.salary.contains("gross") || job.salary.contains("Gross") { return "Gross" }
        return "На руки"
    }

    // MARK: - Card Body

    private var cardBody: some View {
        VStack(alignment: .leading, spacing: 12) {
            companyRow
            titleText
            metaTagsRow
            descriptionText
            Spacer(minLength: 8)
            detailFooter
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
    }

    private var companyRow: some View {
        HStack(spacing: 12) {
            companyBadge
            VStack(alignment: .leading, spacing: 2) {
                Text(job.company)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(NeonTheme.text)
                    .kerning(-0.3)
                    .lineLimit(1)
                Text(relativePostedDate)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(NeonTheme.muted)
            }
            Spacer()
        }
    }

    private var companyBadge: some View {
        Group {
            if let logoUrl = job.companyLogo, let url = URL(string: logoUrl) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let img):
                        img.resizable().aspectRatio(contentMode: .fill)
                    default:
                        companyInitialView
                    }
                }
            } else {
                companyInitialView
            }
        }
        .frame(width: 46, height: 46)
        .clipShape(RoundedRectangle(cornerRadius: 13))
    }

    private var companyInitialView: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 13)
                .fill(NeonTheme.surface2)
            Text(String(job.company.prefix(1)).uppercased())
                .font(.system(size: 18, weight: .heavy))
                .foregroundColor(NeonTheme.text)
        }
    }

    private var titleText: some View {
        Text(job.title)
            .font(.system(size: 23, weight: .bold))
            .foregroundColor(NeonTheme.text)
            .kerning(-0.7)
            .lineLimit(3)
            .minimumScaleFactor(0.7)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var metaTagsRow: some View {
        FlowLayout(spacing: 8) {
            ForEach(metaTags, id: \.text) { tag in
                HStack(spacing: 6) {
                    Image(systemName: tag.icon)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(NeonTheme.muted)
                    Text(tag.text)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(NeonTheme.text)
                        .lineLimit(1)
                        .fixedSize()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .overlay(
                    RoundedRectangle(cornerRadius: 11)
                        .stroke(NeonTheme.border, lineWidth: 1)
                )
            }
        }
    }

    private var metaTags: [(icon: String, text: String)] {
        var tags: [(String, String)] = []
        tags.append(("mappin.and.ellipse", job.location))
        if let format = job.workFormat { tags.append(("building.2", format)) }
        if let exp = job.experience { tags.append(("briefcase", exp)) }
        return Array(tags.prefix(3)).map { (icon: $0.0, text: $0.1) }
    }

    private var descriptionPreview: String {
        if !job.description.isEmpty { return job.description }
        if !job.requirements.isEmpty { return job.requirements.prefix(3).joined(separator: " · ") }
        return job.responsibilities.prefix(3).joined(separator: " · ")
    }

    private var descriptionText: some View {
        Text(descriptionPreview)
            .font(.system(size: 14.5))
            .foregroundColor(NeonTheme.muted)
            .lineSpacing(3)
            .lineLimit(5)
    }

    private var detailFooter: some View {
        VStack(spacing: 0) {
            Divider().overlay(NeonTheme.border)
            HStack {
                Text("Подробнее о вакансии")
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(NeonTheme.text)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(NeonTheme.accent)
            }
            .padding(.top, 14)
        }
    }

    // MARK: - Swipe Indicators

    @ViewBuilder
    private var swipeIndicatorsOverlay: some View {
        ZStack {
            if showLikeIndicator {
                Text("отклик ↑")
                    .font(.system(size: 26, weight: .heavy))
                    .kerning(-0.5)
                    .foregroundColor(NeonTheme.accentText)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                    .background(NeonTheme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .shadow(color: NeonTheme.accent.opacity(0.4), radius: 20, x: 0, y: 8)
                    .opacity(showLikeIndicator ? 1 : 0)
                    .scaleEffect(showLikeIndicator ? 1.0 : 0.8)
            }
            if showDislikeIndicator {
                Text("мимо ←")
                    .font(.system(size: 26, weight: .heavy))
                    .kerning(-0.5)
                    .foregroundColor(NeonTheme.accentText)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                    .background(NeonTheme.passRed)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .opacity(showDislikeIndicator ? 1 : 0)
                    .scaleEffect(showDislikeIndicator ? 1.0 : 0.8)
            }
        }
    }

    // MARK: - Helpers

    private var isNewJob: Bool {
        guard let dateStr = job.postedDate,
              let date = DateUtility.parseISODate(dateStr) else { return false }
        return DateUtility.isNewJob(date)
    }

    private var relativePostedDate: String {
        guard let dateStr = job.postedDate,
              let date = DateUtility.parseISODate(dateStr) else { return "" }
        return DateUtility.relativeTimeString(from: date)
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

    private func updateSwipeIndicators() {
        let threshold: CGFloat = 50
        withAnimation(.easeInOut(duration: 0.15)) {
            showLikeIndicator = dragOffset.width > threshold
            showDislikeIndicator = dragOffset.width < -threshold
        }
    }

    private func handleDragEnd(translation: CGSize, velocity: CGSize) {
        if let action = evaluateSwipe(translation: translation, velocity: velocity) {
            // Questionnaire-gated vacancies don't leave the deck on a like — the deck
            // shows a prompt and keeps the card, so snap it back instead of flinging it off.
            if action == .like && job.externalApplyUrl != nil {
                resetCardPosition()
            } else {
                triggerSwipeAnimation(action: action)
            }
            onSwipe?(action)
        } else {
            resetCardPosition()
        }
    }

    private func evaluateSwipe(translation: CGSize, velocity: CGSize) -> SwipeAction? {
        guard abs(translation.width) > 100 || abs(velocity.width) > 300 else { return nil }
        return translation.width > 0 ? .like : .dislike
    }

    private func triggerSwipeAnimation(action: SwipeAction) {
        let exitX: CGFloat = action == .like ? 1000 : -1000
        withAnimation(.easeInOut(duration: 0.3)) {
            dragOffset = CGSize(width: exitX, height: dragOffset.height)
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

    private func triggerProgrammaticSwipe(_ action: SwipeAction) {
        guard !isProgrammaticallyAnimating && !isDragging else { return }
        isProgrammaticallyAnimating = true
        withAnimation(.easeInOut(duration: 0.1)) {
            showLikeIndicator = action == .like
            showDislikeIndicator = action == .dislike
        }
        let exitX: CGFloat = action == .like ? 1000 : -1000
        withAnimation(.easeInOut(duration: 0.3)) {
            dragOffset = CGSize(width: exitX, height: dragOffset.height)
            isDragging = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            isProgrammaticallyAnimating = false
            dragOffset = .zero
            showLikeIndicator = false
            showDislikeIndicator = false
        }
    }
}

// MARK: - Verified Badge (used in ExpandedJobCardView)

struct VerifiedBadge: View {
    private let telegramBlue = Color(red: 0.2, green: 0.565, blue: 0.925)

    var body: some View {
        ZStack {
            Circle().fill(telegramBlue).frame(width: 14, height: 14)
            Image(systemName: "checkmark")
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(.white)
        }
    }
}

// MARK: - FlowLayout
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrangeSubviews(proposal: proposal, subviews: subviews).size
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
        title: "Senior iOS Developer",
        company: "Яндекс",
        location: "Москва",
        salary: "280k–380k ₽",
        description: "Ищем продуктового разработчика в команду Поиска. Работа над основными сценариями использования, проектирование сложных интерфейсов.",
        companyDescription: "Яндекс — технологическая компания",
        requirements: ["Swift", "SwiftUI", "Combine", "UIKit"],
        responsibilities: ["Разработка фич", "Code review"],
        experience: "От 3 до 6 лет",
        postedDate: ISO8601DateFormatter().string(from: Date().addingTimeInterval(-3600 * 3)),
        workFormat: "Гибрид"
    ))
    .frame(width: 350, height: 500)
    .padding()
    .background(NeonTheme.bg)
}
