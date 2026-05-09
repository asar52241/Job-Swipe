//
//  ChatView.swift
//  Job Swipe
//

import SwiftUI

struct ChatView: View {
    let chat: Chat
    @ObservedObject var viewModel: MessagesViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var messageText: String = ""
    @State private var scrollProxy: ScrollViewProxy?

    var body: some View {
        ZStack {
            NeonTheme.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                customHeader
                messagesScrollView
                inputBar
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            viewModel.loadMessages(for: chat.id)
        }
    }

    // MARK: - Header

    private var customHeader: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(NeonTheme.text)
                    .frame(width: 36, height: 36)
                    .background(NeonTheme.surface2)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(NeonTheme.border, lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(chat.employerName)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(NeonTheme.text)
                    .kerning(-0.4)
                    .lineLimit(1)
                Text(chat.vacancyName)
                    .font(.system(size: 12))
                    .foregroundColor(NeonTheme.muted)
                    .lineLimit(1)
            }

            Spacer()

            avatar
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(NeonTheme.surface)
        .overlay(
            VStack(spacing: 0) {
                Spacer()
                Rectangle().fill(NeonTheme.border).frame(height: 1)
            }
        )
    }

    private var avatar: some View {
        Group {
            if let logoUrl = chat.employerLogoUrl, let url = URL(string: logoUrl) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let img):
                        img.resizable().aspectRatio(contentMode: .fill)
                    default:
                        avatarInitial
                    }
                }
            } else {
                avatarInitial
            }
        }
        .frame(width: 32, height: 32)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var avatarInitial: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10).fill(NeonTheme.surface2)
            Text(String(chat.employerName.prefix(1)).uppercased())
                .font(.system(size: 13, weight: .heavy))
                .foregroundColor(NeonTheme.text)
        }
    }

    // MARK: - Messages

    private var messagesScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(viewModel.messages[chat.id] ?? []) { message in
                        MessageBubbleView(message: message)
                            .id(message.id)
                    }
                    Color.clear
                        .frame(height: 1)
                        .id("bottom")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
            }
            .scrollIndicators(.hidden)
            .onAppear {
                scrollProxy = proxy
                scrollToBottom()
            }
            .onChange(of: viewModel.messages[chat.id]?.count) {
                scrollToBottom()
            }
        }
    }

    // MARK: - Input bar

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Сообщение", text: $messageText, axis: .vertical)
                .textFieldStyle(.plain)
                .foregroundColor(NeonTheme.text)
                .tint(NeonTheme.accent)
                .font(.system(size: 14))
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(NeonTheme.surface2)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(NeonTheme.border, lineWidth: 1))
                .lineLimit(1...5)

            Button(action: sendMessage) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundColor(canSend ? NeonTheme.accentText : NeonTheme.muted)
                    .frame(width: 38, height: 38)
                    .background(canSend ? NeonTheme.accent : NeonTheme.surface2)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(canSend ? NeonTheme.accent : NeonTheme.border, lineWidth: 1))
                    .shadow(
                        color: canSend ? NeonTheme.accent.opacity(0.28) : .clear,
                        radius: 14, x: 0, y: 4
                    )
            }
            .disabled(!canSend)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: canSend)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(NeonTheme.surface)
        .overlay(
            VStack(spacing: 0) {
                Rectangle().fill(NeonTheme.border).frame(height: 1)
                Spacer()
            }
        )
    }

    private var canSend: Bool {
        !messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func sendMessage() {
        let text = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        viewModel.sendMessage(chatId: chat.id, text: text)
        messageText = ""
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { scrollToBottom() }
    }

    private func scrollToBottom() {
        withAnimation { scrollProxy?.scrollTo("bottom", anchor: .bottom) }
    }
}

// MARK: - Message Bubble

struct MessageBubbleView: View {
    let message: Message

    private var isOutgoing: Bool { message.authorType == .applicant }

    var body: some View {
        HStack {
            if isOutgoing { Spacer(minLength: 40) }

            VStack(alignment: isOutgoing ? .trailing : .leading, spacing: 4) {
                Text(message.text)
                    .font(.system(size: 14))
                    .foregroundColor(isOutgoing ? NeonTheme.accentText : NeonTheme.text)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(isOutgoing ? NeonTheme.accent : NeonTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(isOutgoing ? Color.clear : NeonTheme.border, lineWidth: 1)
                    )

                Text(formatMessageTime(message.createdAt))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(NeonTheme.muted)
                    .padding(.horizontal, 4)
            }
            .frame(maxWidth: 260, alignment: isOutgoing ? .trailing : .leading)

            if !isOutgoing { Spacer(minLength: 40) }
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
