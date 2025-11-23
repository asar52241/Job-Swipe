//
//  ProfileView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import SwiftUI

struct ProfileView: View {
    @StateObject private var jobViewModel = JobViewModel()
    @EnvironmentObject private var oauthService: OAuthService
    
    var body: some View {
                NavigationView {
            ZStack {
                // Background color
                Color(red: 246/255, green: 246/255, blue: 246/255)
                    .ignoresSafeArea()
                
                VStack(spacing: 24) {
                    // Profile Header
                    VStack(spacing: 16) {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 80))
                            .foregroundColor(.blue)
                        
                        Text("Профиль")
                            .font(.title)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)
                    }
                    .padding(.top, 40)
                    
                    // Authentication Status
                    VStack(spacing: 20) {
                        // Auth Status Card
                        VStack(spacing: 12) {
                            HStack {
                                Image(systemName: oauthService.isAuthenticated ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                                    .foregroundColor(oauthService.isAuthenticated ? .green : .orange)
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Статус авторизации")
                                        .font(.headline)
                                        .foregroundColor(.primary)
                                    
                                    Text(oauthService.isAuthenticated ? "Авторизован в HeadHunter" : "Не авторизован")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                            }
                            
                            if oauthService.isAuthenticated {
                                Divider()
                                
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text("Источник данных:")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                        
                                        Spacer()
                                        
                                        Text("HeadHunter API")
                                            .font(.caption)
                                            .fontWeight(.medium)
                                            .foregroundColor(.green)
                                    }
                                    
                                    if TokenStorage.shared.getTokenInfo() != nil {
                                        HStack {
                                            Text("Токен:")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                            
                                            Spacer()
                                            
                                            Text("••••••••")
                                                .font(.caption)
                                                .fontWeight(.medium)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                        .padding()
                        .background(Color(.systemBackground).opacity(0.8))
                        .cornerRadius(16)
                        .padding(.horizontal)
                        
                        // Actions
                        VStack(spacing: 12) {
                            NavigationLink(destination: ResumeView()) {
                                HStack {
                                    Image(systemName: "doc.text")
                                    Text("Резюме")
                                }
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.green)
                                .foregroundColor(.white)
                                .cornerRadius(12)
                            }
                            
                            Button {
                                jobViewModel.refreshJobs()
                            } label: {
                                HStack {
                                    Image(systemName: "arrow.clockwise")
                                    Text("Обновить вакансии")
                                }
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.blue)
                                .foregroundColor(.white)
                                .cornerRadius(12)
                            }
                            
                            if oauthService.isAuthenticated {
                                Button {
                                    jobViewModel.logout()
                                } label: {
                                    HStack {
                                        Image(systemName: "rectangle.portrait.and.arrow.right")
                                        Text("Выйти из аккаунта")
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(Color.red)
                                    .foregroundColor(.white)
                                    .cornerRadius(12)
                                }
                            }
                        }
                        .padding(.horizontal)
                    }
                    
                    Spacer()
                    
                    // App Info
                    VStack(spacing: 8) {
                        Text("Hirely")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                        
                        Text("Версия 1.0")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.bottom, 20)
                }
            }
        }
        .navigationTitle("Профиль")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    ProfileView()
        .environmentObject(OAuthService.shared)
} 