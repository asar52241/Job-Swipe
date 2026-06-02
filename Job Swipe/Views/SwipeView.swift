//
//  SwipeView.swift
//  Job Swipe
//

import SwiftUI

struct SwipeView: View {
    @StateObject private var jobViewModel = JobViewModel()
    @StateObject private var swipeDeckViewModel = SwipeDeckViewModel()
    @EnvironmentObject private var oauthService: OAuthService

    @Namespace private var globalCardNamespace
    @State private var expandedJobId: String?
    @State private var isExpanded: Bool = false
    @State private var showFilters: Bool = false
    @State private var externalApplyPrompt: ExternalApplyPrompt?
    @State private var externalSafariUrl: IdentifiedURL?

    var body: some View {
        ZStack {
            NeonTheme.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                neonHeader
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 4)

                liveSignalBar
                    .padding(.horizontal, 18)
                    .padding(.bottom, 14)

                // Main content
                if jobViewModel.isLoading && !jobViewModel.hasJobs {
                    NeonLoadingView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let errorMessage = jobViewModel.errorMessage {
                    NeonErrorView(message: errorMessage) {
                        jobViewModel.refreshJobs()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if jobViewModel.hasJobs {
                    SwipeDeckView(
                        jobs: jobViewModel.jobs,
                        cardNamespace: globalCardNamespace,
                        canLoadMore: jobViewModel.hasMoreJobs,
                        isLoadingMore: jobViewModel.isLoading,
                        onAutoLoadMore: {
                            if jobViewModel.isAuthenticated && jobViewModel.hasMoreJobs && !jobViewModel.isLoading {
                                jobViewModel.loadMoreJobs()
                            }
                        }
                    )
                    .padding(.horizontal, 18)
                } else {
                    NeonEmptyView { jobViewModel.refreshJobs() }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showFilters) {
            SearchFilterView(filters: jobViewModel.activeFilters) { newFilters in
                jobViewModel.applyFilters(newFilters)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.hidden)
        }
        .overlay(alignment: .top) {
            if isExpanded, let expandedId = expandedJobId, let job = jobViewModel.job(withId: expandedId) {
                expandedOverlay(job: job)
            }
        }
        .onAppear {
            if !jobViewModel.hasJobs && !jobViewModel.isLoading && jobViewModel.isAuthenticated {
                jobViewModel.loadJobs()
            }
        }
        .onChange(of: jobViewModel.isAuthenticated) { _, isAuthenticated in
            if isAuthenticated { jobViewModel.ensureJobsLoaded() }
        }
        .sheet(item: $externalApplyPrompt) { prompt in
            ExternalApplySheet(
                prompt: prompt,
                onOpen: {
                    externalSafariUrl = IdentifiedURL(url: prompt.url)
                    externalApplyPrompt = nil
                },
                onCancel: { externalApplyPrompt = nil }
            )
            .presentationDetents([.medium])
        }
        .fullScreenCover(item: $externalSafariUrl) { item in
            SafariView(url: item.url)
                .ignoresSafeArea()
        }
    }

    private func applyFromExpanded(_ job: Job) {
        if job.externalApplyUrl != nil {
            externalApplyPrompt = ExternalApplyPrompt(job: job, candidateUrl: nil)
            return
        }
        Task {
            do {
                _ = try await APIService.shared.applyToJob(vacancyId: job.id, message: nil)
            } catch APIError.requiresExternalApplication(let url) {
                await MainActor.run {
                    externalApplyPrompt = ExternalApplyPrompt(job: job, candidateUrl: url)
                }
            } catch {
                print("❌ Failed to apply: \(error)")
            }
        }
    }

    // MARK: - Header

    private var neonHeader: some View {
        HStack {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(NeonTheme.accent)
                        .frame(width: 30, height: 30)
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(NeonTheme.accentText)
                }
                Text("hirely")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(NeonTheme.text)
                    .kerning(-0.5)
            }

            Spacer()

            HStack(spacing: 8) {
                headerIconButton(systemName: "magnifyingglass")
                headerIconButton(systemName: "slider.horizontal.3", badge: jobViewModel.activeFilters.isActive) {
                    showFilters = true
                }
            }
        }
    }

    private func headerIconButton(
        systemName: String,
        badge: Bool = false,
        action: @escaping () -> Void = {}
    ) -> some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: systemName)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(NeonTheme.text)
                    .frame(width: 36, height: 36)
                    .background(NeonTheme.surface)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(NeonTheme.border, lineWidth: 1))
                if badge {
                    Circle()
                        .fill(NeonTheme.accent)
                        .frame(width: 9, height: 9)
                        .offset(x: 2, y: -2)
                }
            }
        }
    }

    // MARK: - Live Signal Bar

    private var liveSignalBar: some View {
        HStack(spacing: 0) {
            // Left lime badge — vacancies posted within the last 24h
            HStack(spacing: 6) {
                Text("\(jobViewModel.newTodayCount)")
                    .font(.system(size: 14, weight: .heavy, design: .monospaced))
                Text("NEW")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .opacity(0.85)
            }
            .foregroundColor(NeonTheme.accentText)
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(NeonTheme.accent)
            .clipShape(
                .rect(topLeadingRadius: 10, bottomLeadingRadius: 10, bottomTrailingRadius: 0, topTrailingRadius: 0)
            )
            .overlay(
                UnevenRoundedRectangle(topLeadingRadius: 10, bottomLeadingRadius: 10, bottomTrailingRadius: 0, topTrailingRadius: 0)
                    .stroke(NeonTheme.accent, lineWidth: 1)
            )

            // Right side — status + pulse dot
            HStack(spacing: 6) {
                Text("обновлено")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(NeonTheme.text)
                Text("сейчас")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(NeonTheme.muted)
                Spacer()
                PulseDot()
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(NeonTheme.surface)
            .clipShape(
                .rect(topLeadingRadius: 0, bottomLeadingRadius: 0, bottomTrailingRadius: 10, topTrailingRadius: 10)
            )
            .overlay(
                UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 0, bottomTrailingRadius: 10, topTrailingRadius: 10)
                    .stroke(NeonTheme.border, lineWidth: 1)
            )
        }
    }

    // MARK: - Expanded overlay (preserved from original)

    @ViewBuilder
    private func expandedOverlay(job: Job) -> some View {
        ZStack {
            Color.black.opacity(0.5)
                .ignoresSafeArea()
                .onTapGesture { closeExpanded() }
                .zIndex(900)

            VStack(spacing: 0) {
                Spacer(minLength: (UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.windows.first?.safeAreaInsets.top ?? 0) + 44)
                ExpandedJobCardContainer(
                    job: job,
                    namespace: globalCardNamespace,
                    maxContainerHeight: min(UIScreen.main.bounds.height * 0.75, 650),
                    isFavorited: swipeDeckViewModel.isCurrentJobFavorited(),
                    onDislike: {
                        closeExpanded()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            swipeDeckViewModel.handleSwipe(.dislike)
                        }
                    },
                    onLike: {
                        closeExpanded()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            swipeDeckViewModel.handleSwipe(.like)
                        }
                        applyFromExpanded(job)
                    },
                    onFavorite: { swipeDeckViewModel.favoriteCurrentJob() },
                    onClose: { closeExpanded() }
                )
                .zIndex(1000)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .zIndex(1001)
        }
        .transition(.opacity)
    }

    private func closeExpanded() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.9)) {
            isExpanded = false
            expandedJobId = nil
        }
        NotificationCenter.default.post(name: NSNotification.Name("ResetExpandedState"), object: nil)
    }
}

// MARK: - Pulse Dot

struct PulseDot: View {
    @State private var pulsing = false

    var body: some View {
        ZStack {
            Circle()
                .fill(NeonTheme.accent.opacity(0.4))
                .frame(width: 16, height: 16)
                .scaleEffect(pulsing ? 2.2 : 1.0)
                .opacity(pulsing ? 0 : 0.5)
            Circle()
                .fill(Color(hex: "65D900"))
                .frame(width: 8, height: 8)
        }
        .frame(width: 16, height: 16)
        .onAppear {
            withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) {
                pulsing = true
            }
        }
    }
}

// MARK: - Neon Loading / Error / Empty

struct NeonLoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .tint(NeonTheme.accent)
                .scaleEffect(1.4)
            Text("Ищем вакансии...")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(NeonTheme.muted)
        }
    }
}

struct NeonErrorView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 44, weight: .medium))
                .foregroundColor(NeonTheme.passRed)
            Text("Что-то пошло не так")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(NeonTheme.text)
            Text(message)
                .font(.system(size: 14))
                .foregroundColor(NeonTheme.muted)
                .multilineTextAlignment(.center)
            Button("Попробовать снова", action: onRetry)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(NeonTheme.accentText)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(NeonTheme.accent)
                .clipShape(Capsule())
        }
        .padding(.horizontal, 32)
    }
}

struct NeonEmptyView: View {
    let onRefresh: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 44, weight: .medium))
                .foregroundColor(NeonTheme.accent)
            Text("Нет доступных вакансий")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(NeonTheme.text)
            Text("Попробуйте обновить список")
                .font(.system(size: 14))
                .foregroundColor(NeonTheme.muted)
                .multilineTextAlignment(.center)
            Button("Обновить", action: onRefresh)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(NeonTheme.accentText)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(NeonTheme.accent)
                .clipShape(Capsule())
        }
        .padding(.horizontal, 32)
    }
}

#Preview {
    SwipeView()
        .environmentObject(OAuthService.shared)
}
