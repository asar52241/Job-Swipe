//
//  MainTabView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            SwipeView()
                .tabItem {
                    Label("Поиск", systemImage: "magnifyingglass")
                }
            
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