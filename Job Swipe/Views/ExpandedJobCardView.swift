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

    // Current job to display (either full details or original)
    private var displayedJob: Job {
        fullJobDetails ?? job
    }
    
    private let collapseThreshold: CGFloat = 84
    private var safeTopInset: CGFloat {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.windows.first?.safeAreaInsets.top ?? 0
    }
    private let expandedHeaderHeight: CGFloat = 160
    
    var body: some View {
        ZStack(alignment: .top) {
            ZStack(alignment: .top) {
                // Content
                ExpandedJobCardContent(
                    job: displayedJob,
                    topContentInset: expandedHeaderHeight + 20,
                    isLoadingDetails: isLoadingDetails
                )
                .padding(.horizontal, 6)
                .padding(.bottom, 8) // extra space above bottom controls
                .onPreferenceChange(ScrollOffsetPreferenceKey.self) { value in
                    // value is minY in scroll space; negative when scrolled up
                    scrollOffset = value
                }

                // Collapsing header overlay
                headerOverlay
                    .frame(maxWidth: .infinity, alignment: .top)
                    .background(headerBackground)
                    .ignoresSafeArea(edges: .top)
                    .zIndex(10)
            }
            .background(
                // Enhanced background with better visual separation
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(.systemBackground))
                    .shadow(color: .black.opacity(0.25), radius: 20, x: 0, y: 10)
                    .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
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
                            // Vertical close only when gesture starts near the top edge/handle area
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
        .task {
            await loadFullJobDetails()
        }
    }

    // MARK: - Load Full Job Details

    private func loadFullJobDetails() async {
        // Don't reload if we already have full details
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
            await MainActor.run {
                self.isLoadingDetails = false
            }
            print("❌ Failed to load full job details in ExpandedJobCardView: \(error)")
        }
    }
    
    // MARK: - Header Overlay
    private var headerOverlay: some View {
        let progress = min(max(-scrollOffset / collapseThreshold, 0), 1)
        return ZStack(alignment: .top) {
            // Expanded header
            VStack(alignment: .leading, spacing: 10) {
                // Top spacer for safe area (reduced since card is now properly positioned)
                Spacer().frame(height: 20)

                // Large multi-line title
                Text(displayedJob.title)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)

                // Company + verified badge
                HStack(spacing: 4) {
                    Text(displayedJob.company)
                        .font(.headline)
                        .foregroundColor(.secondary)

                    if displayedJob.trusted == true {
                        VerifiedBadge()
                    }
                }

                // Salary / Location
                HStack(spacing: 12) {
                    HStack(spacing: 6) {
                        Image(systemName: "location").foregroundColor(.secondary)
                        Text(displayedJob.location)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    HStack(spacing: 6) {
                        Image(systemName: "dollarsign.circle").foregroundColor(.green)
                        Text(displayedJob.salary)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.green)
                    }
                }

                // Work format row
                if let workFormatString = buildWorkFormatString(for: displayedJob), !workFormatString.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: workFormatIcon(for: displayedJob))
                            .foregroundColor(.purple)
                        Text(workFormatString)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }

                // Posting date
                if let postedDateString = displayedJob.postedDate,
                   let postedDate = DateUtility.parseISODate(postedDateString) {
                    HStack(spacing: 6) {
                        // "New" badge for jobs posted within 48 hours
                        if DateUtility.isNewJob(postedDate) {
                            Text("Новая")
                                .font(.caption2)
                                .fontWeight(.semibold)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Color(red: 0xE8/255, green: 0xDF/255, blue: 0xFF/255))
                                .foregroundColor(Color(red: 0x9A/255, green: 0x5B/255, blue: 0xFF/255))
                                .cornerRadius(4)
                        }

                        // Relative time
                        HStack(spacing: 4) {
                            Image(systemName: "clock")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text(DateUtility.relativeTimeString(from: postedDate))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Divider()
            }
            .padding(.horizontal, 16)
            .frame(height: expandedHeaderHeight + 20)
            .opacity(1 - progress)
            .accessibilityHidden(progress > 0.95)

            // Collapsed bar (appears when scrolling)
            ZStack {
                HStack(spacing: 10) {
                    if let logo = displayedJob.companyLogo, let url = URL(string: logo) {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .empty:
                                Color.clear.frame(width: 24, height: 24)
                            case .success(let image):
                                image.resizable().aspectRatio(contentMode: .fill)
                                    .frame(width: 24, height: 24)
                                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            case .failure:
                                Image(systemName: "building.2.fill")
                                    .resizable().scaledToFit().frame(width: 20, height: 20)
                                    .foregroundColor(.secondary)
                            @unknown default:
                                EmptyView().frame(width: 24, height: 24)
                            }
                        }
                    } else {
                        Image(systemName: "building.2.fill")
                            .resizable().scaledToFit().frame(width: 20, height: 20)
                            .foregroundColor(.secondary)
                    }

                    Text(displayedJob.title)
                        .font(.headline)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .truncationMode(.tail)

                    Spacer()
                }
                .padding(.horizontal, 16)

                // Centered grabber
                Capsule()
                    .fill(Color.secondary.opacity(0.4))
                    .frame(width: 40, height: 5)
            }
            .frame(height: 44 + safeTopInset)
            .padding(.top, safeTopInset)
            .opacity(progress)
            .shadow(color: Color.black.opacity(0.08 * progress), radius: 12, x: 0, y: 4)
            .accessibilityHidden(progress < 0.05)
        }
    }
    
    @ViewBuilder
    private var headerBackground: some View {
        let progress = min(max(-scrollOffset / collapseThreshold, 0), 1)
        // Solid/blurred background for better contrast when collapsed
        Color(.systemBackground)
            .opacity(0.9)
            .overlay(
                Divider()
                    .opacity(progress > 0.5 ? 1 : 0)
                    .padding(.top, (44 + safeTopInset) - 0.5)
            )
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

struct ExpandedJobCardContent: View {
    let job: Job
    let topContentInset: CGFloat
    let isLoadingDetails: Bool

    private var bottomReadablePadding: CGFloat {
        // Keep content readable above the global bottom buttons and home indicator
        let bottomControlsApproxHeight: CGFloat = 60 // button height
        let safeBottom = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.windows.first?.safeAreaInsets.bottom ?? 0
        return safeBottom + bottomControlsApproxHeight + 40 // reasonable padding above buttons
    }
    
    var body: some View {
        ScrollView {
            // Emit scroll offset
            GeometryReader { proxy in
                Color.clear
                    .preference(key: ScrollOffsetPreferenceKey.self, value: proxy.frame(in: .named("ExpandedScroll")).minY)
                    .frame(height: 0)
            }.frame(height: 0)
            
            VStack(alignment: .leading, spacing: 16) {
                // Loading indicator
                if isLoadingDetails {
                    HStack {
                        Spacer()
                        VStack(spacing: 8) {
                            ProgressView()
                            Text("Загрузка...")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 20)
                }

                // Sections (header moved to overlay)
                if !job.requirements.isEmpty {
                    Section(header: Text("Требования").font(.headline)) {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(job.requirements, id: \.self) { req in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "checkmark.circle.fill").foregroundColor(.blue)
                                    Text(req)
                                        .font(.body)
                                        .foregroundColor(.primary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                    }
                }

                if !job.responsibilities.isEmpty {
                    Section(header: Text("Обязанности").font(.headline)) {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(job.responsibilities, id: \.self) { resp in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "circle.fill").font(.system(size: 6)).foregroundColor(.secondary)
                                    Text(resp)
                                        .font(.body)
                                        .foregroundColor(.primary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                    }
                }

                let hasAnyText = !job.companyDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                Section(header: Text("О компании").font(.headline)) {
                    Text(hasAnyText ? job.companyDescription : "Описание недоступно")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                
                // Bottom spacer to keep the last lines visible above the bottom bar / home indicator
                Spacer(minLength: bottomReadablePadding)
            }
            .padding(.horizontal, 16)
            .padding(.top, topContentInset)
            .padding(.bottom, 8)
        }
        .coordinateSpace(name: "ExpandedScroll")
    }
} 