//
//  Message.swift
//  Job Swipe
//
//  Created by Claude Code on 08.12.2025.
//

import Foundation

/// Represents a single message in a conversation with an employer
struct Message: Codable, Identifiable, Equatable {
    let id: String
    let chatId: String
    let text: String
    let authorId: String
    let authorType: MessageAuthorType
    let createdAt: Date
    let state: MessageState

    init(
        id: String,
        chatId: String,
        text: String,
        authorId: String,
        authorType: MessageAuthorType,
        createdAt: Date,
        state: MessageState = .read
    ) {
        self.id = id
        self.chatId = chatId
        self.text = text
        self.authorId = authorId
        self.authorType = authorType
        self.createdAt = createdAt
        self.state = state
    }
}

/// Type of message author
enum MessageAuthorType: String, Codable {
    case applicant  // Job seeker (current user)
    case employer   // Company representative
}

/// Message read/delivery state
enum MessageState: String, Codable {
    case unread
    case read
    case sent
}
