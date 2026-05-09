import SwiftUI
import UIKit

// MARK: - Scroll Offset PreferenceKey
private struct ScrollOffsetPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

// MARK: - Expanded Container
struct ExpandedJobCardContainer: View {
    let job: Job
    let namespace: Namespace.ID
    let maxContainerHeight: CGFloat
    let isFavorited: Bool
    let onDislike: () -> Void
    let onLike: () -> Void
    let onFavorite: () -> Void
    let onClose: () -> Void

    @State private var dragTranslation: CGSize = .zero
    @State private var gestureMode: GestureMode = .undecided
    @State private var scrollOffset: CGFloat = 0
    @State private var fullJobDetails: Job?
    @State private var isLoadingDetails: Bool = false

    private enum GestureMode { case undecided, horizontal, vertical }

    private var displayedJob: Job { fullJobDetails ?? job }

    private let collapseThreshold: CGFloat = 84
    private var safeTopInset: CGFloat {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.windows.first?.safeAreaInsets.top ?? 0
    }
    private let expandedHeaderHeight: CGFloat = 220

    var body: some View {
        ZStack(alignment: .top) {
            ZStack(alignment: .top) {
                ExpandedJobCardContent(
                    job: displayedJob,
                    topContentInset: expandedHeaderHeight + 14,
                    isLoadingDetails: isLoadingDetails
                )
                .padding(.horizontal, 6)
                .padding(.bottom, 8)
                .onPreferenceChange(ScrollOffsetPreferenceKey.self) { value in
                    scrollOffset = value
                }

                headerOverlay
                    .frame(maxWidth: .infinity, alignment: .top)
                    .background(headerBackground)
                    .ignoresSafeArea(edges: .top)
                    .zIndex(10)
            }
            .background(
                RoundedRectangle(cornerRadius: NeonTheme.cardRadius, style: .continuous)
                    .fill(NeonTheme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NeonTheme.cardRadius, style: .continuous)
                    .stroke(NeonTheme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: NeonTheme.cardRadius, style: .continuous))
            .shadow(color: .black.opacity(0.5), radius: 30, x: 0, y: 15)
        }
        .frame(maxWidth: .infinity)
        .frame(height: maxContainerHeight)
        .frame(maxHeight: .infinity, alignment: .center)
        .matchedGeometryEffect(id: job.id, in: namespace)
        .offset(dragTranslation)
        .gesture(
            DragGesture(minimumDistance: 10, coordinateSpace: .local)
                .onChanged { value in
                    if gestureMode == .undecided {
                        if abs(value.translation.width) > abs(value.translation.height) + 20 {
                            gestureMode = .horizontal
                        } else if value.translation.height > 0 && value.startLocation.y < 60 {
                            gestureMode = .vertical
                        }
                    }
                    switch gestureMode {
                    case .horizontal:
                        dragTranslation.width = value.translation.width
                        dragTranslation.height = 0
                    case .vertical:
                        dragTranslation.height = max(0, value.translation.height)
                        dragTranslation.width = 0
                    case .undecided:
                        break
                    }
                }
                .onEnded { value in
                    defer {
                        dragTranslation = .zero
                        gestureMode = .undecided
                    }
                    switch gestureMode {
                    case .horizontal:
                        let horizontalMovement = abs(value.translation.width)
                        let horizontalVelocity = abs(value.velocity.width)
                        let shouldLike = value.translation.width > 0
                        let passesThreshold = horizontalMovement > 100 || horizontalVelocity > 300
                        if passesThreshold {
                            if shouldLike { onLike() } else { onDislike() }
                        }
                    case .vertical:
                        if value.translation.height > 120 { onClose() }
                    case .undecided:
                        break
                    }
                }
        )
        .padding(.horizontal, 16)
        .ignoresSafeArea(.all)
        .task { await loadFullJobDetails() }
    }

    // MARK: - Async load

    private func loadFullJobDetails() async {
        guard fullJobDetails == nil else { return }
        isLoadingDetails = true
        do {
            let jobDetail = try await APIService.shared.getJobDetails(id: job.id)
            let fullJob = JobDataAdapter.shared.convertJobDetail(jobDetail)
            await MainActor.run {
                self.fullJobDetails = fullJob
                self.isLoadingDetails = false
            }
        } catch {
            await MainActor.run { self.isLoadingDetails = false }
            print("❌ Failed to load full job details: \(error)")
        }
    }

    // MARK: - Header overlay

    private var headerOverlay: some View {
        let progress = min(max(-scrollOffset / collapseThreshold, 0), 1)
        return ZStack(alignment: .top) {
            expandedHeader.opacity(1 - progress)
            collapsedBar.opacity(progress)
        }
    }

    private var expandedHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
            Spacer().frame(height: 16)

            // Lime salary block — same gradient as JobCardView, condensed
            ZStack(alignment: .leading) {
                LinearGradient(
                    colors: [NeonTheme.accent, NeonTheme.accentDark],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isNewJob ? "NEW · На руки" : "На руки")
                            .font(.system(size: 10, weight: .bold))
                            .kerning(0.9)
                            .foregroundColor(NeonTheme.accentText.opacity(0.7))
                            .textCase(.uppercase)
                        Text(displayedJob.salary)
                            .font(.system(size: 22, weight: .heavy))
                            .foregroundColor(NeonTheme.accentText)
                            .kerning(-0.8)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .clipShape(RoundedRectangle(cornerRadius: 14))

            Text(displayedJob.title)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(NeonTheme.text)
                .kerning(-0.6)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Text(displayedJob.company)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(NeonTheme.text)
                if displayedJob.trusted == true { VerifiedBadge() }
                Text("·").foregroundColor(NeonTheme.muted)
                Text(displayedJob.location)
                    .font(.system(size: 12))
                    .foregroundColor(NeonTheme.muted)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .frame(height: expandedHeaderHeight + 14, alignment: .top)
    }

    private var collapsedBar: some View {
        ZStack {
            HStack(spacing: 10) {
                if let logo = displayedJob.companyLogo, let url = URL(string: logo) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let img):
                            img.resizable().aspectRatio(contentMode: .fill)
                                .frame(width: 24, height: 24)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        default:
                            collapsedAvatarFallback
                        }
                    }
                } else {
                    collapsedAvatarFallback
                }
                Text(displayedJob.title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(NeonTheme.text)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 16)

            Capsule()
                .fill(NeonTheme.muted.opacity(0.5))
                .frame(width: 40, height: 4)
        }
        .frame(height: 44 + safeTopInset)
        .padding(.top, safeTopInset)
    }

    private var collapsedAvatarFallback: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6).fill(NeonTheme.surface2)
            Text(String(displayedJob.company.prefix(1)).uppercased())
                .font(.system(size: 11, weight: .heavy))
                .foregroundColor(NeonTheme.text)
        }
        .frame(width: 24, height: 24)
    }

    @ViewBuilder
    private var headerBackground: some View {
        let progress = min(max(-scrollOffset / collapseThreshold, 0), 1)
        ZStack {
            NeonTheme.surface
            if progress > 0.5 {
                Rectangle()
                    .fill(NeonTheme.border)
                    .frame(height: 1)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.top, 0)
            }
        }
    }

    private var isNewJob: Bool {
        guard let str = displayedJob.postedDate, let date = DateUtility.parseISODate(str) else { return false }
        return DateUtility.isNewJob(date)
    }
}

// MARK: - Expanded Content

struct ExpandedJobCardContent: View {
    let job: Job
    let topContentInset: CGFloat
    let isLoadingDetails: Bool

    private var bottomReadablePadding: CGFloat {
        let bottomControlsApproxHeight: CGFloat = 60
        let safeBottom = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.windows.first?.safeAreaInsets.bottom ?? 0
        return safeBottom + bottomControlsApproxHeight + 40
    }

    var body: some View {
        ScrollView {
            GeometryReader { proxy in
                Color.clear
                    .preference(key: ScrollOffsetPreferenceKey.self, value: proxy.frame(in: .named("ExpandedScroll")).minY)
                    .frame(height: 0)
            }.frame(height: 0)

            VStack(alignment: .leading, spacing: 18) {
                if isLoadingDetails {
                    HStack {
                        Spacer()
                        VStack(spacing: 8) {
                            ProgressView().tint(NeonTheme.accent)
                            Text("Загружаем детали…")
                                .font(.system(size: 11))
                                .foregroundColor(NeonTheme.muted)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 20)
                }

                if !job.description.isEmpty {
                    Text(job.description)
                        .font(.system(size: 14))
                        .foregroundColor(NeonTheme.text)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !job.responsibilities.isEmpty {
                    section(label: "Чем предстоит заниматься") {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(job.responsibilities, id: \.self) { item in
                                HStack(alignment: .top, spacing: 10) {
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(NeonTheme.accent)
                                        .frame(width: 6, height: 6)
                                        .padding(.top, 8)
                                    Text(item)
                                        .font(.system(size: 13.5))
                                        .foregroundColor(NeonTheme.text)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }

                if !job.requirements.isEmpty {
                    section(label: "Что от вас ждут") {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(Array(job.requirements.enumerated()), id: \.offset) { index, req in
                                HStack(alignment: .top, spacing: 12) {
                                    Text("\(index + 1)")
                                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                                        .foregroundColor(NeonTheme.accent)
                                        .frame(width: 20, height: 20)
                                        .background(NeonTheme.accent.opacity(0.13))
                                        .clipShape(RoundedRectangle(cornerRadius: 5))
                                    Text(req)
                                        .font(.system(size: 13.5))
                                        .foregroundColor(NeonTheme.text)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                    }
                }

                let hasCompanyText = !job.companyDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                if hasCompanyText {
                    section(label: "О компании") {
                        Text(job.companyDescription)
                            .font(.system(size: 13.5))
                            .foregroundColor(NeonTheme.text)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(NeonTheme.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(NeonTheme.border, lineWidth: 1))
                    }
                }

                Spacer(minLength: bottomReadablePadding)
            }
            .padding(.horizontal, 16)
            .padding(.top, topContentInset)
            .padding(.bottom, 8)
        }
        .coordinateSpace(name: "ExpandedScroll")
    }

    @ViewBuilder
    private func section<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(label.uppercased())
                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                .foregroundColor(NeonTheme.muted)
                .kerning(1.0)
            content()
        }
    }
}
