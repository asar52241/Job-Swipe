//
//  Job_SwipeApp.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import SwiftUI

@main
struct Job_SwipeApp: App {
    @StateObject private var oauthService = OAuthService.shared
    @StateObject private var themeManager = ThemeManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(oauthService)
                .environmentObject(themeManager)
                .preferredColorScheme(themeManager.colorScheme)
                .onOpenURL { url in
                    handleURL(url)
                }
        }
    }

    /// Handles incoming URLs for OAuth callback
    private func handleURL(_ url: URL) {
        print("📱 App received URL: \(url.absoluteString)")

        guard url.scheme == "jobswipe" else {
            print("⚠️ Unsupported URL scheme: \(url.scheme ?? "none")")
            return
        }

        if url.host == "oauth" {
            OAuthService.shared.handleCallback(url: url)
            return
        }

        print("⚠️ Unknown URL host: \(url.host ?? "none")")
    }
}
