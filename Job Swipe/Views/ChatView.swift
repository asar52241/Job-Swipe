//
//  ChatView.swift
//  Job Swipe
//
//  Created by Claude Code on 08.12.2025.
//

import SwiftUI

struct ChatView: View {
    let chat: Chat
    @ObservedObject var viewModel: MessagesViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var messageText: String = ""
    @State private var scrollProxy: ScrollViewProxy?

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Messages list
                messagesScrollView

                Divider()

                // Message input
                messageInputView
            }
            .background(Color(red: 246/255, green: 246/255, blue: 246/255))
            .navigationTitle(chat.employerName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Закрыть") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                viewModel.loadMessages(for: chat.id)
            }
        }
    }

    private var messagesScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(viewModel.messages[chat.id] ?? []) { message in
                        MessageBubbleView(message: message)
                            .id(message.id)
                    }

                    // Invisible anchor for auto-scroll
                    Color.clear
                        .frame(height: 1)
                        .id("bottom")
                }
                .padding()
            }
            .onAppear {
                scrollProxy = proxy
                scrollToBottom()
            }
            .onChange(of: viewModel.messages[chat.id]?.count) {
                scrollToBottom()
            }
        }
    }

    private var messageInputView: some View {
        HStack(spacing: 12) {
            // Text field
            TextField("Сообщение", text: $messageText, axis: .vertical)
                .textFieldStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(.systemBackground))
                .cornerRadius(20)
                .lineLimit(1...5)

            // Send button
            Button(action: sendMessage) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 32))
                    .foregroundColor(messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .gray : .blue)
            }
            .disabled(messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(red: 246/255, green: 246/255, blue: 246/255))
    }

    private func sendMessage() {
        let text = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        viewModel.sendMessage(chatId: chat.id, text: text)
        messageText = ""

        // Scroll to bottom after sending
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            scrollToBottom()
        }
    }

    private func scrollToBottom() {
        withAnimation {
            scrollProxy?.scrollTo("bottom", anchor: .bottom)
        }
    }
}

// MARK: - Message Bubble View
struct MessageBubbleView: View {
    let message: Message

    var body: some View {
        HStack {
            if message.authorType == .applicant {
                Spacer()
            }

            VStack(alignment: message.authorType == .applicant ? .trailing : .leading, spacing: 4) {
                // Message text
                Text(message.text)
                    .font(.body)
                    .foregroundColor(message.authorType == .applicant ? .white : .primary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        message.authorType == .applicant
                            ? Color.blue
                            : Color(.systemBackground)
                    )
                    .cornerRadius(18)

                // Timestamp
                Text(formatMessageTime(message.createdAt))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 4)
            }
            .frame(maxWidth: 260, alignment: message.authorType == .applicant ? .trailing : .leading)

            if message.authorType == .employer {
                Spacer()
            }
        }
    }

    private func formatMessageTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        let calendar = Calendar.current
        let now = Date()

        if calendar.isDateInToday(date) {
            formatter.dateFormat = "HH:mm"
        } else if calendar.isDateInYesterday(date) {
            formatter.dateFormat = "'Вчера,' HH:mm"
        } else if calendar.component(.year, from: date) == calendar.component(.year, from: now) {
            formatter.locale = Locale(identifier: "ru_RU")
            formatter.dateFormat = "d MMM, HH:mm"
        } else {
            formatter.locale = Locale(identifier: "ru_RU")
            formatter.dateFormat = "d MMM yyyy, HH:mm"
        }

        return formatter.string(from: date)
    }
}

#Preview {
    let chat = Chat(
        id: "1",
        vacancyId: "vac_1",
        vacancyName: "iOS разработчик",
        employerName: "Яндекс",
        lastMessage: "Здравствуйте!",
        lastMessageDate: Date(),
        unreadCount: 0
    )

    return ChatView(chat: chat, viewModel: MessagesViewModel())
}
