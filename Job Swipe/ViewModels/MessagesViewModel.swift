//
//  MessagesViewModel.swift
//  Job Swipe
//
//  Created by Claude Code on 08.12.2025.
//

import Foundation
import Combine

@MainActor
class MessagesViewModel: ObservableObject {
    @Published var chats: [Chat] = []
    @Published var messages: [String: [Message]] = [:] // chatId -> messages
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    private let apiService: APIService
    private let oauthService: OAuthService
    private var cancellables = Set<AnyCancellable>()

    init(
        apiService: APIService = APIService.shared,
        oauthService: OAuthService = OAuthService.shared
    ) {
        self.apiService = apiService
        self.oauthService = oauthService

        // Observe authentication status
        self.oauthService.$isAuthenticated
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isAuthenticated in
                guard let self = self else { return }
                if isAuthenticated {
                    // Load chats from API when authenticated
                    self.loadChats()
                } else {
                    // Clear chats on logout
                    self.chats = []
                    self.messages = [:]
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Public Methods

    /// Loads all chats from API
    func loadChats() {
        guard oauthService.isAuthenticated else {
            errorMessage = "Требуется авторизация"
            return
        }

        isLoading = true
        errorMessage = nil

        // TODO: Implement API call to /negotiations
        // Future endpoint: GET https://api.hh.ru/negotiations
        // Response will contain list of conversations with employers

        Task {
            await MainActor.run {
                self.isLoading = false
                // API integration pending - chats will be loaded from HH.ru
                self.chats = []
            }
        }
    }

    /// Loads messages for a specific chat
    func loadMessages(for chatId: String) {
        guard oauthService.isAuthenticated else {
            errorMessage = "Требуется авторизация"
            return
        }

        // Check if messages already loaded
        if messages[chatId] != nil {
            return
        }

        isLoading = true
        errorMessage = nil

        // TODO: Implement API call to /negotiations/{id}/messages
        // Future endpoint: GET https://api.hh.ru/negotiations/{negotiation_id}/messages
        // Response will contain messages for this specific conversation

        Task {
            await MainActor.run {
                self.isLoading = false
                // API integration pending - messages will be loaded from HH.ru
                self.messages[chatId] = []
            }
        }
    }

    /// Sends a message in a chat
    func sendMessage(chatId: String, text: String) {
        guard oauthService.isAuthenticated else {
            errorMessage = "Требуется авторизация"
            return
        }

        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }

        // TODO: Implement API call to send message
        // Future endpoint: POST https://api.hh.ru/negotiations/{negotiation_id}/messages
        // Body: { "message": "text content" }

        Task {
            // Simulate API delay
            try? await Task.sleep(nanoseconds: 200_000_000)

            await MainActor.run {
                // Create new message
                let newMessage = Message(
                    id: UUID().uuidString,
                    chatId: chatId,
                    text: text,
                    authorId: "current_user",
                    authorType: .applicant,
                    createdAt: Date(),
                    state: .sent
                )

                // Add to messages
                if self.messages[chatId] != nil {
                    self.messages[chatId]?.append(newMessage)
                } else {
                    self.messages[chatId] = [newMessage]
                }

                // Update chat's last message
                if let index = self.chats.firstIndex(where: { $0.id == chatId }) {
                    var updatedChat = self.chats[index]
                    updatedChat = Chat(
                        id: updatedChat.id,
                        vacancyId: updatedChat.vacancyId,
                        vacancyName: updatedChat.vacancyName,
                        employerName: updatedChat.employerName,
                        employerLogoUrl: updatedChat.employerLogoUrl,
                        lastMessage: text,
                        lastMessageDate: Date(),
                        unreadCount: 0
                    )
                    self.chats[index] = updatedChat
                }
            }
        }
    }

    /// Marks all messages in a chat as read
    func markAsRead(chatId: String) {
        // TODO: Implement API call to mark messages as read
        // Future endpoint: PUT https://api.hh.ru/negotiations/{negotiation_id}/messages/read

        if let index = chats.firstIndex(where: { $0.id == chatId }) {
            var updatedChat = chats[index]
            updatedChat = Chat(
                id: updatedChat.id,
                vacancyId: updatedChat.vacancyId,
                vacancyName: updatedChat.vacancyName,
                employerName: updatedChat.employerName,
                employerLogoUrl: updatedChat.employerLogoUrl,
                lastMessage: updatedChat.lastMessage,
                lastMessageDate: updatedChat.lastMessageDate,
                unreadCount: 0
            )
            chats[index] = updatedChat
        }
    }

    /// Returns total count of unread messages across all chats
    var totalUnreadCount: Int {
        chats.reduce(0) { $0 + $1.unreadCount }
    }
}
