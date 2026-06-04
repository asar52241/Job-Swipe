//
//  MessagesView.swift
//  Job Swipe
//

import SwiftUI

struct MessagesView: View {
    @EnvironmentObject private var oauthService: OAuthService
    @StateObject private var viewModel = MessagesViewModel()
    @State private var selectedChat: Chat?
    @State private var filter: ChatFilter = .all

    var body: some View {
        ZStack {
            NeonTheme.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                neonHeader
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 14)

                if !viewModel.chats.isEmpty {
                    filterChips
                        .padding(.bottom, 6)
                }

                if viewModel.isLoading && viewModel.chats.isEmpty {
                    NeonLoadingView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let error = viewModel.errorMessage, viewModel.chats.isEmpty {
                    NeonErrorView(message: error) { viewModel.loadChats() }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.chats.isEmpty {
                    NeonEmptyView { viewModel.loadChats() }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    chatsList
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .refreshable { viewModel.loadChats() }
        .sheet(item: $selectedChat) { chat in
            ChatView(chat: chat, viewModel: viewModel)
        }
    }

    // MARK: - Header

    private var neonHeader: some View {
        HStack {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(NeonTheme.accent)
                        .frame(width: 28, height: 28)
                    Image(systemName: "message.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(NeonTheme.accentText)
                }
                Text("Сообщения")
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundColor(NeonTheme.text)
                    .kerning(-0.7)
            }
            Spacer()
            Button {} label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(NeonTheme.text)
                    .frame(width: 36, height: 36)
                    .background(NeonTheme.surface)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(NeonTheme.border, lineWidth: 1))
            }
        }
    }

    // MARK: - Filter Chips

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(ChatFilter.allCases) { f in
                    filterChip(f)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
        }
    }

    @ViewBuilder
    private func filterChip(_ f: ChatFilter) -> some View {
        let isActive = filter == f
        let count = f.count(in: viewModel.chats)
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { filter = f }
        } label: {
            HStack(spacing: 6) {
                Text(f.label).font(.system(size: 12, weight: isActive ? .bold : .medium))
                Text("\(count)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .opacity(isActive ? 0.6 : 1.0)
                    .foregroundColor(isActive ? NeonTheme.accentText : NeonTheme.muted)
            }
            .foregroundColor(isActive ? NeonTheme.accentText : NeonTheme.text)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(isActive ? NeonTheme.accent : NeonTheme.surface)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(isActive ? NeonTheme.accent : NeonTheme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - List

    private var chatsList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(filtered.enumerated()), id: \.element.id) { idx, chat in
                    ChatRowView(chat: chat, isLast: idx == filtered.count - 1)
                        .onTapGesture {
                            selectedChat = chat
                            viewModel.markAsRead(chatId: chat.id)
                        }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityIdentifier("chat-row-\(chat.id)")
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private var filtered: [Chat] {
        filter.apply(to: viewModel.chats)
    }
}

// MARK: - Filter

enum ChatFilter: CaseIterable, Identifiable {
    case all, unread, archived
    var id: Self { self }
    var label: String {
        switch self {
        case .all: return "Все"
        case .unread: return "Непрочитанные"
        case .archived: return "Архив"
        }
    }
    func count(in chats: [Chat]) -> Int { apply(to: chats).count }
    func apply(to chats: [Chat]) -> [Chat] {
        switch self {
        case .all: return chats
        case .unread: return chats.filter { $0.unreadCount > 0 }
        case .archived: return [] // No archived flag on Chat model today
        }
    }
}

// MARK: - Chat Row

struct ChatRowView: View {
    let chat: Chat
    let isLast: Bool

    private var isUnread: Bool { chat.unreadCount > 0 }
    private var isOutgoing: Bool { chat.lastMessage?.hasPrefix("Вы:") ?? false }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            avatar
            VStack(alignment: .leading, spacing: 4) {
                row1
                Text(chat.vacancyName)
                    .font(.system(size: 14))
                    .foregroundColor(NeonTheme.muted)
                    .kerning(-0.2)
                    .lineLimit(1)
                row3
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(rowBackground)
        .overlay(
            HStack(spacing: 0) {
                Rectangle()
                    .fill(isUnread ? NeonTheme.accent : Color.clear)
                    .frame(width: 2)
                Spacer()
            }
        )
        .overlay(
            VStack(spacing: 0) {
                Spacer()
                if !isLast {
                    Rectangle().fill(NeonTheme.border).frame(height: 1)
                }
            }
        )
    }

    private var rowBackground: some View {
        Group {
            if isUnread {
                NeonTheme.accent.opacity(0.06)
            } else {
                Color.clear
            }
        }
    }

    private var avatar: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let urlStr = chat.employerLogoUrl, let url = URL(string: urlStr) {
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
            .frame(width: 46, height: 46)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    private var avatarInitial: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14).fill(NeonTheme.surface2)
            Text(String(chat.employerName.prefix(1)).uppercased())
                .font(.system(size: 17, weight: .heavy))
                .foregroundColor(NeonTheme.text)
        }
    }

    private var row1: some View {
        HStack(spacing: 8) {
            Text(chat.employerName)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(NeonTheme.text)
                .kerning(-0.5)
                .lineLimit(1)
            Spacer(minLength: 4)
            if !chat.formattedLastMessageTime.isEmpty {
                Text(chat.formattedLastMessageTime)
                    .font(.system(size: 12, weight: isUnread ? .bold : .medium, design: .monospaced))
                    .foregroundColor(isUnread ? NeonTheme.accent : NeonTheme.muted)
            }
        }
    }

    private var row3: some View {
        HStack(spacing: 8) {
            if let last = chat.lastMessage {
                HStack(spacing: 4) {
                    if isOutgoing {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(NeonTheme.muted)
                    }
                    Text(isOutgoing ? String(last.dropFirst(3)).trimmingCharacters(in: .whitespaces) : last)
                        .font(.system(size: 14, weight: isUnread ? .medium : .regular))
                        .foregroundColor(isUnread ? NeonTheme.text : NeonTheme.muted)
                        .kerning(-0.1)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            if isUnread {
                Text("\(chat.unreadCount)")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .foregroundColor(NeonTheme.accentText)
                    .padding(.horizontal, 6)
                    .frame(minWidth: 20, minHeight: 20)
                    .background(NeonTheme.accent)
                    .clipShape(Capsule())
            }
        }
        .padding(.top, 2)
    }
}

#Preview {
    MessagesView()
        .environmentObject(OAuthService.shared)
}
