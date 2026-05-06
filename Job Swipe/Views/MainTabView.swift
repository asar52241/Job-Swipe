//
//  MainTabView.swift
//  Job Swipe
//

import SwiftUI

struct MainTabView: View {
    @StateObject private var messagesViewModel = MessagesViewModel()
    @State private var selectedTab = 0

    private struct TabItem {
        let tag: Int
        let icon: String
        let label: String
    }

    private let tabs = [
        TabItem(tag: 0, icon: "magnifyingglass", label: "Лента"),
        TabItem(tag: 1, icon: "message",          label: "Сообщ."),
        TabItem(tag: 2, icon: "tray.full",         label: "Активность"),
        TabItem(tag: 3, icon: "clock",             label: "История"),
        TabItem(tag: 4, icon: "person.crop.circle",label: "Профиль"),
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
                HistoryView()
                    .tag(3)
                ProfileView()
                    .tag(4)
            }
            .toolbar(.hidden, for: .tabBar)
            .safeAreaInset(edge: .bottom) {
                // Reserve space so content scrolls above the floating tab bar
                Color.clear.frame(height: 82)
            }

            neonTabBar
                .padding(.horizontal, 18)
                .padding(.bottom, 22)
        }
        .ignoresSafeArea(edges: .bottom)
    }

    // MARK: - Floating Pill Tab Bar

    private var neonTabBar: some View {
        HStack(spacing: 0) {
            ForEach(tabs, id: \.tag) { tab in
                tabButton(tab)
            }
        }
        .frame(height: 60)
        .background(NeonTheme.surface)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(NeonTheme.border, lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 20, x: 0, y: 8)
    }

    @ViewBuilder
    private func tabButton(_ tab: TabItem) -> some View {
        let isActive = selectedTab == tab.tag
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                selectedTab = tab.tag
            }
        } label: {
            if isActive {
                HStack(spacing: 6) {
                    Image(systemName: tab.icon)
                        .font(.system(size: 15, weight: .semibold))
                    Text(tab.label)
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundColor(NeonTheme.accentText)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(NeonTheme.accent)
                .clipShape(Capsule())
            } else {
                Image(systemName: tab.icon)
                    .font(.system(size: 16, weight: .regular))
                    .foregroundColor(NeonTheme.muted)
            }
        }
        .frame(maxWidth: .infinity)
        .buttonStyle(.plain)
    }
}

#Preview {
    MainTabView()
        .environmentObject(OAuthService.shared)
}
