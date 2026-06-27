//
//  MainTabView.swift
//  Job Swipe
//

import SwiftUI

extension Notification.Name {
    /// Posted to jump back to the Поиск (swipe feed) tab — e.g. the empty
    /// Избранное state's "Перейти в ленту" button.
    static let switchToSearchTab = Notification.Name("switchToSearchTab")
}

struct MainTabView: View {
    @StateObject private var messagesViewModel = MessagesViewModel()
    @State private var selectedTab = 0

    private struct TabItem {
        let tag: Int
        let icon: String
        let label: String
    }

    private let tabs = [
        TabItem(tag: 0, icon: "magnifyingglass",   label: "Поиск"),
        TabItem(tag: 1, icon: "message",           label: "Чаты"),
        TabItem(tag: 2, icon: "tray.full",         label: "Отклики"),
        TabItem(tag: 3, icon: "person.crop.circle",label: "Профиль"),
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                SwipeView()
                    .tag(0)
                MessagesView()
                    .environmentObject(messagesViewModel)
                    .tag(1)
                ActivityView()
                    .tag(2)
                ProfileView()
                    .tag(3)
            }
            .toolbar(.hidden, for: .tabBar)
            .safeAreaInset(edge: .bottom) {
                // Reserve space so content scrolls above the floating tab bar.
                // Tab bar = 66pt height + 18pt bottom padding = 84pt; the extra
                // ~28pt keeps in-content controls (e.g. swipe action buttons)
                // from crowding the pill.
                Color.clear.frame(height: 112)
            }

            neonTabBar
                .padding(.horizontal, 12)
                .padding(.bottom, 18)
        }
        .ignoresSafeArea(edges: .bottom)
        .onReceive(NotificationCenter.default.publisher(for: .switchToSearchTab)) { _ in
            withAnimation(.spring(response: 0.38, dampingFraction: 0.76)) {
                selectedTab = 0
            }
        }
    }

    // MARK: - Floating Pill Tab Bar

    private var neonTabBar: some View {
        // Each tab fills an equal slot so icons are evenly distributed across
        // the entire pill width — no dead space at the edges.
        HStack(spacing: 0) {
            ForEach(tabs, id: \.tag) { tab in
                tabButton(tab)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 66)
        .background(NeonTheme.surface)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(NeonTheme.border, lineWidth: 1))
        .shadow(color: .black.opacity(0.18), radius: 10, x: 0, y: 4)
    }

    @ViewBuilder
    private func tabButton(_ tab: TabItem) -> some View {
        let isActive = selectedTab == tab.tag
        Button {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.76)) {
                selectedTab = tab.tag
            }
        } label: {
            HStack(spacing: isActive ? 6 : 0) {
                Image(systemName: tab.icon)
                    .font(.system(size: 19, weight: isActive ? .semibold : .regular))
                    .foregroundColor(isActive ? NeonTheme.accentText : NeonTheme.muted)

                if isActive {
                    Text(tab.label)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(NeonTheme.accentText)
                        .fixedSize()
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.75, anchor: .leading)),
                            removal:   .opacity.combined(with: .scale(scale: 0.75, anchor: .leading))
                        ))
                }
            }
            .padding(.horizontal, isActive ? 14 : 8)
            .padding(.vertical,   isActive ? 9 : 8)
            .background(Capsule().fill(isActive ? NeonTheme.accent : Color.clear))
            .animation(.spring(response: 0.38, dampingFraction: 0.76), value: isActive)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    MainTabView()
        .environmentObject(OAuthService.shared)
}
