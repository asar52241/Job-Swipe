//
//  ContentView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var oauthService: OAuthService

    var body: some View {
        Group {
            if oauthService.isAuthenticated {
                authenticatedView
            } else {
                AuthenticationView()
            }
        }
        .animation(.easeInOut(duration: 0.3), value: oauthService.isAuthenticated)
    }

    // MARK: - Authenticated View

    @ViewBuilder
    private var authenticatedView: some View {
        MainTabView()
    }

}

#Preview {
    ContentView()
        .environmentObject(OAuthService.shared)
}
