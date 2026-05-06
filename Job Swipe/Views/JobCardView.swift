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

    private let dataPersistence = DataPersistence.shared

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
            .shadow(color: .black.opacity(0.5), radius: 30, x: 0, y: 15)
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
                colors: [NeonTheme.accent, NeonTheme.accentDark],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Subtle grid overlay
            GeometryReader { geo in
                Canvas { ctx, size in
                    let step: CGFloat = 20
                    var x: CGFloat = 0
                    while x <= size.width {
                        ctx.stroke(Path { p in p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height)) },
                                   with: .color(.black.opacity(0.04)), lineWidth: 1)
                        x += step
                    }
                    var y: CGFloat = 0
                    while y <= size.height {
                        ctx.stroke(Path { p in p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y)) },
                                   with: .color(.black.opacity(0.04)), lineWidth: 1)
                        y += step
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(salaryNoteLabel)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(NeonTheme.accentText.opacity(0.6))
                            .kerning(1.0)
                            .textCase(.uppercase)
                        Text(job.salary)
                            .font(.system(size: 26, weight: .heavy))
                            .foregroundColor(NeonTheme.accentText)
                            .kerning(-0.8)
                    }
                    Spacer()
                    if isNewJob {
                        Text("NEW")
                            .font(.system(size: 9, weight: .bold))
                            .kerning(0.8)
                            .foregroundColor(NeonTheme.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(NeonTheme.accentText)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 20)
        }
        .frame(height: 90)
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
            Spacer(minLength: 0)
            skillTagsRow
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
    }

    private var companyRow: some View {
        HStack(spacing: 10) {
            companyBadge
            VStack(alignment: .leading, spacing: 1) {
                Text(job.company)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(NeonTheme.text)
                    .lineLimit(1)
                Text(relativePostedDate)
                    .font(.system(size: 11))
                    .foregroundColor(NeonTheme.muted)
            }
            Spacer()
            if let _ = dataPersistence.getLastSwipeAction(for: job.id) {
                seenBadge
            }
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
        .frame(width: 32, height: 32)
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private var companyInitialView: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9)
                .fill(NeonTheme.surface2)
            Text(String(job.company.prefix(1)).uppercased())
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(NeonTheme.text)
        }
    }

    private var titleText: some View {
        Text(job.title)
            .font(.system(size: 22, weight: .bold))
            .foregroundColor(NeonTheme.text)
            .kerning(-0.6)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var metaTagsRow: some View {
        HStack(spacing: 6) {
            ForEach(metaTags, id: \.self) { tag in
                Text(tag)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(NeonTheme.muted)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(NeonTheme.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(NeonTheme.border, lineWidth: 1)
                    )
            }
        }
    }

    private var metaTags: [String] {
        var tags: [String] = []
        tags.append(job.location)
        if let format = job.workFormat { tags.append(format) }
        if let exp = job.experience { tags.append(exp) }
        return Array(tags.prefix(3))
    }

    private var descriptionText: some View {
        Text(job.description)
            .font(.system(size: 12.5))
            .foregroundColor(NeonTheme.muted)
            .lineSpacing(4)
            .lineLimit(2)
    }

    private var skillTagsRow: some View {
        let skills = job.requirements.prefix(4)
        return HStack(spacing: 6) {
            ForEach(Array(skills), id: \.self) { skill in
                Text("·\(skill)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(NeonTheme.text)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(.clear)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().stroke(NeonTheme.border, lineWidth: 1)
                    )
            }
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

    private var seenBadge: some View {
        Group {
            if let action = dataPersistence.getLastSwipeAction(for: job.id) {
                Image(systemName: action == .like ? "heart.fill" : "xmark")
                    .font(.system(size: 11))
                    .foregroundColor(action == .like ? NeonTheme.accent : NeonTheme.passRed)
                    .padding(6)
                    .background(NeonTheme.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
    }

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
            triggerSwipeAnimation(action: action)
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

// MARK: - FlowLayout (kept for compatibility)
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
