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
    @State private var showSimilar = false
    @State private var similarCount: Int?

    private var isRejected: Bool { chat.status == .rejected }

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
            loadSimilarCount()
        }
        .sheet(isPresented: $showSimilar) {
            SimilarVacanciesView(vacancyName: chat.vacancyName, vacancyId: chat.vacancyId)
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

    private var messages: [Message] { viewModel.messages[chat.id] ?? [] }

    private var messagesScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    if let first = messages.first {
                        ConversationDateChip(date: first.createdAt)
                    }
                    ForEach(messages) { message in
                        messageRow(for: message)
                            .id(message.id)
                    }
                    if isRejected {
                        NextStepsBlock(
                            similarCount: similarCount,
                            roleTitle: chat.vacancyName,
                            onSimilar: { showSimilar = true },
                            onFeedback: prefillFeedback
                        )
                        .padding(.top, 2)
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

    /// A rejection from the employer renders as the humane "Решение по отклику"
    /// card; everything else stays a plain bubble.
    @ViewBuilder
    private func messageRow(for message: Message) -> some View {
        if isRejected && message.authorType == .employer {
            RejectionCardView(
                employerText: message.text,
                date: message.createdAt,
                employerName: chat.employerName,
                logoUrl: chat.employerLogoUrl
            )
        } else {
            MessageBubbleView(message: message)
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

    /// "Запросить развёрнутый фидбек" — drops a polite, editable template into the
    /// composer. There is no server-side messaging API yet, so the user reviews
    /// and sends it themselves.
    private func prefillFeedback() {
        messageText = "Спасибо за ответ! Подскажите, пожалуйста, что можно усилить в резюме под такие роли?"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { scrollToBottom() }
    }

    /// Best-effort count for the "N похожих вакансий" button. Failure is silent —
    /// the button simply falls back to "Похожие вакансии".
    private func loadSimilarCount() {
        guard isRejected, similarCount == nil else { return }
        // Approximate teaser count using the role word (first token of the
        // cleaned title) in the default city — this mirrors the cascade's
        // workhorse tier, so it isn't strangled by the full branded title.
        let core = SimilarVacanciesViewModel.coreKeyword(
            from: chat.vacancyName, employer: chat.employerName
        )
        guard let keyword = core.split(separator: " ").first.map(String.init) else { return }
        Task {
            let response = try? await APIService.shared.searchVacancies(
                page: 0, perPage: 1, keyword: keyword
            )
            if let found = response?.found {
                await MainActor.run { similarCount = found }
            }
        }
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

// MARK: - Conversation date chip

struct ConversationDateChip: View {
    let date: Date

    var body: some View {
        Text(label)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundColor(NeonTheme.muted)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(NeonTheme.surface)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(NeonTheme.border, lineWidth: 1))
            .frame(maxWidth: .infinity)
    }

    private var label: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Сегодня" }
        if calendar.isDateInYesterday(date) { return "Вчера" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "d MMMM"
        return formatter.string(from: date)
    }
}

// MARK: - Rejection card (per v-neon-conversation design)

struct RejectionCardView: View {
    let employerText: String
    let date: Date
    let employerName: String
    let logoUrl: String?

    var body: some View {
        HStack(alignment: .bottom, spacing: 9) {
            avatar
            VStack(alignment: .leading, spacing: 4) {
                card
                Text(timeLabel)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(NeonTheme.mutedDim)
                    .padding(.horizontal, 4)
            }
            Spacer(minLength: 24)
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Label
            HStack(spacing: 7) {
                Circle().fill(NeonTheme.coral).frame(width: 7, height: 7)
                Text("РЕШЕНИЕ ПО ОТКЛИКУ")
                    .font(.system(size: 11, weight: .bold))
                    .kerning(0.9)
                    .foregroundColor(NeonTheme.coral)
            }
            .padding(.horizontal, 15)
            .padding(.top, 12)

            // Headline
            Text("В этот раз — не сложилось")
                .font(.system(size: 17.5, weight: .bold))
                .kerning(-0.5)
                .foregroundColor(NeonTheme.text)
                .padding(.horizontal, 15)
                .padding(.top, 7)

            // Body
            Text(bodyText)
                .font(.system(size: 14))
                .foregroundColor(NeonTheme.muted)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 15)
                .padding(.top, 8)
                .padding(.bottom, 13)

            // Footer — kept on file
            HStack(spacing: 9) {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(NeonTheme.accent)
                Text("Профиль сохранён — напишем, если откроется подходящая роль")
                    .font(.system(size: 12.5))
                    .foregroundColor(NeonTheme.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(NeonTheme.accent.opacity(0.05))
            .overlay(
                Rectangle().fill(NeonTheme.border).frame(height: 1),
                alignment: .top
            )
        }
        .background(NeonTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(NeonTheme.border, lineWidth: 1))
    }

    /// SuperJob only gives the raw `status_text`; if it's just a terse label,
    /// show a humane default instead of a bare "Отказ".
    private var bodyText: String {
        let trimmed = employerText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count >= 25 { return trimmed }
        return "Спасибо, что откликнулись. Мы внимательно посмотрели резюме, но в этот раз выбрали кандидата с более близким опытом."
    }

    private var avatar: some View {
        Group {
            if let logoUrl, let url = URL(string: logoUrl) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let img): img.resizable().aspectRatio(contentMode: .fill)
                    default: avatarInitial
                    }
                }
            } else {
                avatarInitial
            }
        }
        .frame(width: 30, height: 30)
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private var avatarInitial: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9).fill(NeonTheme.surface2)
            Text(String(employerName.prefix(1)).uppercased())
                .font(.system(size: 12, weight: .heavy))
                .foregroundColor(NeonTheme.text)
        }
    }

    private var timeLabel: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "d MMM, HH:mm"
        return formatter.string(from: date)
    }
}

// MARK: - "Что дальше" helper modules

struct NextStepsBlock: View {
    let similarCount: Int?
    let roleTitle: String
    let onSimilar: () -> Void
    let onFeedback: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("ЧТО ДАЛЬШЕ")
                .font(.system(size: 11, weight: .bold))
                .kerning(1.1)
                .foregroundColor(NeonTheme.mutedDim)
                .padding(.leading, 2)

            // Similar vacancies — accent
            Button(action: onSimilar) {
                HStack(spacing: 12) {
                    Image(systemName: "rectangle.stack.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(NeonTheme.accentText)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(similarTitle)
                            .font(.system(size: 14.5, weight: .bold))
                            .kerning(-0.3)
                            .foregroundColor(NeonTheme.accentText)
                        Text("\(roleTitle) · совпадение по роли")
                            .font(.system(size: 12))
                            .foregroundColor(NeonTheme.accentText.opacity(0.7))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(NeonTheme.accentText)
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 13)
                .background(NeonTheme.accent)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)

            // Request feedback — surface
            Button(action: onFeedback) {
                HStack(spacing: 12) {
                    Image(systemName: "bubble.left.and.text.bubble.right")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundColor(NeonTheme.muted)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Запросить развёрнутый фидбэк")
                            .font(.system(size: 14.5, weight: .semibold))
                            .kerning(-0.3)
                            .foregroundColor(NeonTheme.text)
                        Text("Что усилить в резюме под такие роли")
                            .font(.system(size: 12))
                            .foregroundColor(NeonTheme.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(NeonTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(NeonTheme.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, 39)
        .padding(.top, 4)
    }

    private var similarTitle: String {
        if let n = similarCount, n > 0 { return "\(n) похожих вакансий" }
        return "Похожие вакансии"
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
        unreadCount: 0,
        status: .rejected
    )

    return ChatView(chat: chat, viewModel: MessagesViewModel())
}
