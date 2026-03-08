//
//  MainTabView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import SwiftUI

struct MainTabView: View {
    @StateObject private var messagesViewModel = MessagesViewModel()

    var body: some View {
        TabView {
            SwipeView()
                .tabItem {
                    Label("Поиск", systemImage: "magnifyingglass")
                }

            MessagesView()
                .environmentObject(messagesViewModel)
                .tabItem {
                    Label("Сообщения", systemImage: "message")
                }
                .badge(messagesViewModel.totalUnreadCount > 0 ? messagesViewModel.totalUnreadCount : 0)

            ActivityView()
                .tabItem {
                    Label("Активность", systemImage: "tray.full")
                }

            HistoryView()
                .tabItem {
                    Label("История", systemImage: "clock")
                }

            ProfileView()
                .tabItem {
                    Label("Профиль", systemImage: "person.crop.circle")
                }
        }
        .accentColor(.blue)
    }
}

#Preview {
    MainTabView()
        .environmentObject(OAuthService.shared)
} 