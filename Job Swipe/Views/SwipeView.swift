//
//  SwipeView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import SwiftUI

struct SwipeView: View {
    @StateObject private var jobViewModel = JobViewModel()
    @StateObject private var swipeDeckViewModel = SwipeDeckViewModel()
    @EnvironmentObject private var oauthService: OAuthService
    
    // Expand-in-place state
    @Namespace private var globalCardNamespace
    @State private var expandedJobId: String?
    @State private var isExpanded: Bool = false
    
    var body: some View {
        NavigationView {
            ZStack {
                // Background color
                Color(red: 246/255, green: 246/255, blue: 246/255)
                    .ignoresSafeArea()
                
                VStack(spacing: 16) {
                    // Header with progress and auth controls
                    VStack(spacing: 8) {
                        // Top bar with title and refresh
                        HStack {
                            Text("Hirely")
                                .font(.largeTitle)
                                .fontWeight(.bold)
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            // Refresh button
                            Button {
                                jobViewModel.refreshJobs()
                            } label: {
                                Image(systemName: "arrow.clockwise")
                                    .font(.title2)
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.top)
                    
                    // Loop indicator
                    if swipeDeckViewModel.hasLooped {
                        loopIndicator
                    }
                    
                    // Main content
                    if jobViewModel.isLoading {
                        LoadingView()
                    } else if let errorMessage = jobViewModel.errorMessage {
                        ErrorView(message: errorMessage) {
                            jobViewModel.refreshJobs()
                        }
                    } else if jobViewModel.hasJobs {
                        SwipeDeckView(
                            jobs: jobViewModel.jobs,
                            cardNamespace: globalCardNamespace,
                            onAutoLoadMore: {
                                // ✨ Auto-load more jobs when needed
                                if jobViewModel.isAuthenticated && jobViewModel.hasMoreJobs && !jobViewModel.isLoading {
                                    jobViewModel.loadMoreJobs()
                                }
                            }
                        )
                        .padding(.horizontal)
                        // 🐞 Bug fix: Removed redundant onAppear and onChange since SwipeDeckView handles updates internally
                    } else {
                        EmptyStateView {
                            jobViewModel.refreshJobs()
                        }
                    }
                    
                    Spacer()
                }
            }
        }
        .navigationTitle("Поиск")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(isExpanded ? .hidden : .visible, for: .tabBar)
        .overlay {
            // Full-screen expanded overlay
            if isExpanded, let expandedId = expandedJobId, let job = jobViewModel.job(withId: expandedId) {
                ZStack {
                    // Full screen dim including status bar, nav, and tab bar
                    Color.black.opacity(0.4)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .ignoresSafeArea(.all, edges: .all)
                        .onTapGesture { 
                            closeExpanded()
                        }
                        .transition(.opacity)
                        .zIndex(900)
                    
                    // Expanded card content
                    VStack(spacing: 0) {
                        // Proper top safe area spacing (44pt minimum from system UI)
                        Spacer(minLength: (UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.windows.first?.safeAreaInsets.top ?? 0) + 44)
                        ExpandedJobCardContainer(
                            job: job,
                            namespace: globalCardNamespace,
                            maxContainerHeight: min(UIScreen.main.bounds.height * 0.75, 650),
                            isFavorited: swipeDeckViewModel.isCurrentJobFavorited(),
                            onDislike: {
                                closeExpanded()
                                // Handle dislike action
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                    swipeDeckViewModel.handleSwipe(.dislike)
                                }
                            },
                            onLike: {
                                closeExpanded()
                                // Handle like + apply
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                    swipeDeckViewModel.handleSwipe(.like)
                                }
                                Task {
                                    do {
                                        _ = try await APIService.shared.applyToJob(vacancyId: job.id, message: nil)
                                        // Could show apply toast here if needed
                                    } catch {
                                        print("❌ Failed to apply to job: \(error)")
                                    }
                                }
                            },
                            onFavorite: {
                                swipeDeckViewModel.favoriteCurrentJob()
                            },
                            onClose: {
                                closeExpanded()
                            }
                        )
                        .zIndex(1000)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.scale.combined(with: .opacity))
                    .zIndex(1001)
                }

                // Bottom action buttons for expanded view - Glassmorphism style
                if isExpanded {
                    GeometryReader { screenGeometry in
                        VStack {
                            Spacer()

                            // Glassmorphism action panel
                            BottomButtonsView(
                                onLike: {
                                    closeExpanded()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                        swipeDeckViewModel.handleSwipe(.like)
                                    }
                                    Task {
                                        do {
                                            _ = try await APIService.shared.applyToJob(vacancyId: job.id, message: nil)
                                        } catch {
                                            print("Failed to apply to job: \(error)")
                                        }
                                    }
                                },
                                onPass: {
                                    closeExpanded()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                        swipeDeckViewModel.handleSwipe(.dislike)
                                    }
                                },
                                onFavorite: {
                                    swipeDeckViewModel.favoriteCurrentJob()
                                },
                                isFavorited: swipeDeckViewModel.isCurrentJobFavorited(),
                                onBack: {
                                    closeExpanded()
                                }
                            )
                            .padding(.bottom, 12 + screenGeometry.safeAreaInsets.bottom)
                        }
                    }
                    .zIndex(1002)
                }
            }
        }
        .onAppear {
            // 🐞 Bug fix: Always try to load jobs if we don't have any and are authenticated
            if !jobViewModel.hasJobs && !jobViewModel.isLoading {
                if jobViewModel.isAuthenticated {
                    jobViewModel.loadJobs()
                } else {
                    // Clear any previous error messages when not authenticated
                    jobViewModel.clearError()
                }
            }
        }
        .onChange(of: jobViewModel.isAuthenticated) { _, isAuthenticated in
            // 🐞 Bug fix: Load jobs when authentication status changes to true
            if isAuthenticated {
                jobViewModel.ensureJobsLoaded()
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func closeExpanded() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.9)) {
            isExpanded = false
            expandedJobId = nil
        }
        // Notify SwipeDeckView to reset its state
        NotificationCenter.default.post(name: NSNotification.Name("ResetExpandedState"), object: nil)
    }
    
    // MARK: - Loop Indicator
    
    @ViewBuilder
    private var loopIndicator: some View {
        HStack {
            Image(systemName: "arrow.triangle.2.circlepath")
                .foregroundColor(.orange)
            Text("Вы просмотрели все вакансии! Показываем их снова.")
                .font(.subheadline)
                .foregroundColor(.orange)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.1))
        .cornerRadius(20)
        .transition(.scale.combined(with: .opacity))
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: swipeDeckViewModel.hasLooped)
    }
}

// MARK: - Supporting Views

struct LoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Загружаем отличные вакансии...")
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ErrorView: View {
    let message: String
    let onRetry: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 50))
                .foregroundColor(.orange)
            
            Text("Что-то пошло не так")
                .font(.headline)
            
            Text(message)
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            Button("Попробовать снова", action: onRetry)
                .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct EmptyStateView: View {
    let onRefresh: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 50))
                .foregroundColor(.blue)
            
            Text("Нет доступных вакансий")
                .font(.headline)
            
            Text("Попробуйте обновить список или проверьте подключение к интернету")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            Button("Обновить", action: onRefresh)
                .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    SwipeView()
        .environmentObject(OAuthService.shared)
}