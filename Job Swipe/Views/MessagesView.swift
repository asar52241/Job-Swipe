//
//  MessagesView.swift
//  Job Swipe
//
//  Created by Claude Code on 08.12.2025.
//

import SwiftUI

struct MessagesView: View {
    @EnvironmentObject private var oauthService: OAuthService
    @StateObject private var viewModel = MessagesViewModel()
    @State private var selectedChat: Chat?

    var body: some View {
        NavigationView {
            ZStack {
                // Background color
                Color(red: 246/255, green: 246/255, blue: 246/255)
                    .ignoresSafeArea()

                content
            }
            .navigationTitle("Сообщения")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                viewModel.loadChats()
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading && viewModel.chats.isEmpty {
            loadingView
        } else if viewModel.chats.isEmpty && !viewModel.isLoading {
            emptyStateView
        } else if let error = viewModel.errorMessage {
            errorView(error)
        } else {
            chatsList
        }
    }

    private var loadingView: some View {
        VStack(spacing: 20) {
            ProgressView()
                .scaleEffect(1.5)
                .tint(.blue)

            Text("Загружаем сообщения...")
                .font(.body)
                .foregroundColor(.secondary)
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 20) {
            // Header
            VStack(spacing: 12) {
                Image(systemName: "message")
                    .font(.system(size: 50))
                    .foregroundColor(.blue)

                Text("Сообщения")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
            }
            .padding(.top, 40)

            // Empty state content
            VStack(spacing: 16) {
                Text("У вас пока нет сообщений")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Text("Когда вы откликнетесь на вакансию и работодатель напишет вам, сообщения появятся здесь")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Button("Обновить") {
                    viewModel.loadChats()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
            }
            .padding(.vertical, 20)
            .background(Color(.systemBackground).opacity(0.7))
            .cornerRadius(16)
            .padding(.horizontal)

            Spacer()
        }
    }

    private func errorView(_ error: String) -> some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 50))
                .foregroundColor(.orange)

            Text("Ошибка загрузки")
                .font(.title2)
                .fontWeight(.semibold)

            Text(error)
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Button("Повторить") {
                viewModel.loadChats()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }

    private var chatsList: some View {
        List {
            ForEach(viewModel.chats) { chat in
                ChatRowView(chat: chat)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .padding(.vertical, 4)
                    .onTapGesture {
                        selectedChat = chat
                        viewModel.markAsRead(chatId: chat.id)
                    }
            }
        }
        .listStyle(.plain)
        .background(Color.clear)
        .sheet(item: $selectedChat) { chat in
            ChatView(chat: chat, viewModel: viewModel)
        }
    }
}

// MARK: - Chat Row View
struct ChatRowView: View {
    let chat: Chat

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Company logo or placeholder
            AsyncImage(url: URL(string: chat.employerLogoUrl ?? "")) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } placeholder: {
                ZStack {
                    Circle()
                        .fill(Color.blue.opacity(0.1))
                    Image(systemName: "building.2")
                        .foregroundColor(.blue)
                }
            }
            .frame(width: 50, height: 50)
            .clipShape(Circle())

            // Chat info
            VStack(alignment: .leading, spacing: 4) {
                // Company name
                Text(chat.employerName)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .lineLimit(1)
                    .foregroundColor(.primary)

                // Vacancy name
                Text(chat.vacancyName)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(1)

                // Last message
                if let lastMessage = chat.lastMessage {
                    HStack(alignment: .top, spacing: 4) {
                        Text(lastMessage)
                            .font(.body)
                            .foregroundColor(chat.unreadCount > 0 ? .primary : .secondary)
                            .fontWeight(chat.unreadCount > 0 ? .medium : .regular)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }

            Spacer()

            // Time and unread badge
            VStack(alignment: .trailing, spacing: 6) {
                // Time
                if let _ = chat.lastMessageDate {
                    Text(chat.formattedLastMessageTime)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Unread badge
                if chat.unreadCount > 0 {
                    Text("\(chat.unreadCount)")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .frame(minWidth: 20, minHeight: 20)
                        .padding(.horizontal, 6)
                        .background(Color.blue)
                        .clipShape(Circle())
                }
            }
        }
        .padding()
        .background(Color(.systemBackground).opacity(0.8))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
    }
}

#Preview {
    MessagesView()
        .environmentObject(OAuthService.shared)
}
