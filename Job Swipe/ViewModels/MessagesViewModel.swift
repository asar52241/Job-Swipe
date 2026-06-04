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

    /// Loads all chats from API.
    ///
    /// SuperJob doesn't expose a separate chats/negotiations resource — every
    /// vacancy the user has applied to is a thread surfaced via
    /// `/2.0/messages/history/all/`. We reuse the same call ActivityView uses
    /// and project each application into a `Chat`.
    func loadChats() {
        guard oauthService.isAuthenticated else {
            errorMessage = "Требуется авторизация"
            return
        }

        isLoading = true
        errorMessage = nil

        Task {
            do {
                let response = try await apiService.loadApplications(page: 0, perPage: 50)
                self.chats = Self.chatsFrom(applications: response.items)
                self.messages = Self.initialMessagesFrom(applications: response.items)
                self.errorMessage = nil
            } catch {
                print("❌ Error loading chats: \(error)")
                self.errorMessage = error.localizedDescription
            }
            self.isLoading = false
        }
    }

    private static func initialMessagesFrom(applications: [SuperJobApplication]) -> [String: [Message]] {
        var result: [String: [Message]] = [:]
        for item in applications {
            let chatId = item.id
            var msgs: [Message] = []
            if let body = item.body?.trimmingCharacters(in: .whitespacesAndNewlines), !body.isEmpty {
                let date = item.dateSent.map { Date(timeIntervalSince1970: TimeInterval($0)) } ?? Date()
                msgs.append(Message(
                    id: chatId + "-cover",
                    chatId: chatId,
                    text: body,
                    authorId: "current_user",
                    authorType: .applicant,
                    createdAt: date,
                    state: .sent
                ))
            }
            // 🐞 Bug fix: the employer's response (отказ/приглашение) arrives in
            // `status`/`status_text`, not in the cover-letter `body`. It was being
            // dropped here, so rejections shown on the SuperJob site never appeared
            // in the in-app chat thread.
            if let employerMessage = employerResponseMessage(for: item) {
                msgs.append(employerMessage)
            }
            result[chatId] = msgs
        }
        return result
    }

    /// Builds the employer-side message (rejection / invitation / reply) for an
    /// application thread, or `nil` when the employer hasn't responded yet.
    ///
    /// SuperJob's `/2.0/messages/history/all/` delivers the employer's reaction
    /// only via `status` / `status_text` on the thread summary — there is no
    /// separate per-thread message body — so we project that status into a
    /// `.employer` message bubble.
    private static func employerResponseMessage(for item: SuperJobApplication) -> Message? {
        let hasResponse = item.hasUpdates || item.statusIndicatesResponse
        let status = ApplicationStatus.fromSuperJob(
            status: item.status,
            statusText: item.statusText,
            hasResponse: false
        )
        // Only surface a real employer reaction; "Отправлено"/"Просмотрено" are
        // statuses, not messages from the employer.
        guard hasResponse || status == .rejected || status == .invited else { return nil }

        let trimmedStatusText = item.statusText?.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = (trimmedStatusText?.isEmpty == false) ? trimmedStatusText! : status.displayName
        let date = item.dateSent.map { Date(timeIntervalSince1970: TimeInterval($0)) } ?? Date()

        return Message(
            id: item.id + "-employer",
            chatId: item.id,
            text: text,
            authorId: "employer",
            authorType: .employer,
            createdAt: date,
            state: .unread
        )
    }

    private static func chatsFrom(applications: [SuperJobApplication]) -> [Chat] {
        applications.map { item in
            let vacancyId = item.vacancyId.map(String.init) ?? item.vacancy?.id ?? item.id
            let lastDate = item.dateSent.map { Date(timeIntervalSince1970: TimeInterval($0)) }
            // Prefer the employer's response (отказ/приглашение) for the preview;
            // fall back to the cover letter, then the title.
            let employerPreview = employerResponseMessage(for: item)?.text
            let coverPreview = item.body?.trimmingCharacters(in: .whitespacesAndNewlines)
            let lastMessage = employerPreview
                ?? (coverPreview?.isEmpty == false ? coverPreview : item.title)
            let unread = item.hasUpdates ? 1 : 0
            let hasResponse = item.hasUpdates || item.statusIndicatesResponse
            let status = ApplicationStatus.fromSuperJob(
                status: item.status,
                statusText: item.statusText,
                hasResponse: hasResponse
            )

            return Chat(
                id: item.id,
                vacancyId: vacancyId,
                vacancyName: item.positionName ?? item.vacancy?.profession ?? "Вакансия",
                employerName: item.firmName ?? item.vacancy?.firmName ?? "Компания",
                employerLogoUrl: item.vacancy?.logoUrl,
                lastMessage: lastMessage,
                lastMessageDate: lastDate,
                unreadCount: unread,
                status: status
            )
        }
        .sorted { ($0.lastMessageDate ?? .distantPast) > ($1.lastMessageDate ?? .distantPast) }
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

        // Messages are pre-populated from the cover letter in loadChats().
        // Nothing more to load until a dedicated thread API is available.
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
        // Future endpoint: SuperJob send message API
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
                        unreadCount: 0,
                        status: updatedChat.status
                    )
                    self.chats[index] = updatedChat
                }
            }
        }
    }

    /// Marks all messages in a chat as read
    func markAsRead(chatId: String) {
        // TODO: Implement API call to mark messages as read
        // Future endpoint: SuperJob mark message read API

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
                unreadCount: 0,
                status: updatedChat.status
            )
            chats[index] = updatedChat
        }
    }

    /// Returns total count of unread messages across all chats
    var totalUnreadCount: Int {
        chats.reduce(0) { $0 + $1.unreadCount }
    }
}
