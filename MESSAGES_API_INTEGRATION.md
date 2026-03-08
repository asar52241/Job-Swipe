# API интеграция для раздела "Сообщения"

## Обзор

Раздел "Сообщения" в настоящее время работает с mock-данными. Этот документ описывает необходимые эндпоинты HH.ru API для полной интеграции.

## 📁 Структура файлов

### Модели
- `Models/Chat.swift` - модель чата (переписка по вакансии)
- `Models/Message.swift` - модель отдельного сообщения

### ViewModels
- `ViewModels/MessagesViewModel.swift` - управляет списком чатов и сообщениями

### Views
- `Views/MessagesView.swift` - список чатов
- `Views/ChatView.swift` - экран переписки
- `Views/MainTabView.swift` - обновлён для добавления таба "Сообщения"

## 🔌 Необходимые API эндпоинты HH.ru

### 1. Получение списка переписок (negotiations)

**Endpoint:** `GET https://api.hh.ru/negotiations`

**Описание:** Возвращает список всех переговоров (откликов с перепиской) текущего пользователя.

**Параметры запроса:**
- `page` (integer) - номер страницы (по умолчанию 0)
- `per_page` (integer) - количество элементов на странице (по умолчанию 20, макс 100)

**Заголовки:**
```
Authorization: Bearer {access_token}
```

**Пример ответа:**
```json
{
  "items": [
    {
      "id": "123456",
      "state": {
        "id": "response",
        "name": "Отклик"
      },
      "created_at": "2025-12-08T10:30:00+0300",
      "updated_at": "2025-12-08T14:15:00+0300",
      "has_updates": true,
      "vacancy": {
        "id": "98765",
        "name": "Senior iOS разработчик",
        "url": "https://api.hh.ru/vacancies/98765"
      },
      "employer": {
        "id": "12345",
        "name": "Яндекс",
        "logo_urls": {
          "90": "https://...",
          "240": "https://..."
        }
      },
      "messages_url": "https://api.hh.ru/negotiations/123456/messages"
    }
  ],
  "found": 5,
  "pages": 1,
  "page": 0,
  "per_page": 20
}
```

**Использование в коде:**
- Метод: `MessagesViewModel.loadChats()` (строка 43)
- Заменить mock-данные вызовом API

---

### 2. Получение сообщений в переписке

**Endpoint:** `GET https://api.hh.ru/negotiations/{negotiation_id}/messages`

**Описание:** Возвращает все сообщения в конкретной переписке.

**Параметры пути:**
- `negotiation_id` (string) - ID переговора

**Заголовки:**
```
Authorization: Bearer {access_token}
```

**Пример ответа:**
```json
{
  "items": [
    {
      "id": "msg_001",
      "author": {
        "id": "employer_123",
        "participant_type": "employer"
      },
      "text": "Здравствуйте! Мы рассмотрели ваше резюме...",
      "created_at": "2025-12-08T10:30:00+0300",
      "read_state": "read"
    },
    {
      "id": "msg_002",
      "author": {
        "id": "applicant_456",
        "participant_type": "applicant"
      },
      "text": "Добрый день! Благодарю за отклик...",
      "created_at": "2025-12-08T11:15:00+0300",
      "read_state": "read"
    }
  ],
  "found": 2
}
```

**Использование в коде:**
- Метод: `MessagesViewModel.loadMessages(for:)` (строка 66)
- Заменить mock-данные вызовом API

---

### 3. Отправка сообщения

**Endpoint:** `POST https://api.hh.ru/negotiations/{negotiation_id}/messages`

**Описание:** Отправляет новое сообщение в переписку.

**Параметры пути:**
- `negotiation_id` (string) - ID переговора

**Заголовки:**
```
Authorization: Bearer {access_token}
Content-Type: application/json
```

**Тело запроса:**
```json
{
  "message": "Текст сообщения"
}
```

**Пример ответа:**
```json
{
  "id": "msg_003",
  "author": {
    "id": "applicant_456",
    "participant_type": "applicant"
  },
  "text": "Текст сообщения",
  "created_at": "2025-12-08T12:00:00+0300",
  "read_state": "sent"
}
```

**Использование в коде:**
- Метод: `MessagesViewModel.sendMessage(chatId:text:)` (строка 96)
- Заменить mock-реализацию вызовом API

---

### 4. Отметка сообщений как прочитанных

**Endpoint:** `PUT https://api.hh.ru/negotiations/{negotiation_id}/messages/read`

**Описание:** Отмечает все непрочитанные сообщения в переписке как прочитанные.

**Параметры пути:**
- `negotiation_id` (string) - ID переговора

**Заголовки:**
```
Authorization: Bearer {access_token}
```

**Пример ответа:**
```json
{
  "success": true
}
```

**Использование в коде:**
- Метод: `MessagesViewModel.markAsRead(chatId:)` (строка 129)
- Добавить вызов API

---

## 🛠 Шаги интеграции

### 1. Добавить новые методы в APIService

В файле `Services/APIService.swift` добавить:

```swift
// MARK: - Messages API

/// Loads list of negotiations (conversations)
func loadNegotiations(page: Int = 0, perPage: Int = 20) async throws -> HHNegotiationsResponse {
    await ensureValidToken()

    var components = URLComponents(string: "\(baseURL)/negotiations")!
    components.queryItems = [
        URLQueryItem(name: "page", value: "\(page)"),
        URLQueryItem(name: "per_page", value: "\(perPage)")
    ]

    let request = try createAuthenticatedRequest(url: components.url!)
    let (data, response) = try await URLSession.shared.data(for: request)

    try handleHTTPResponse(response)
    return try JSONDecoder().decode(HHNegotiationsResponse.self, from: data)
}

/// Loads messages for a specific negotiation
func loadMessages(negotiationId: String) async throws -> HHMessagesResponse {
    await ensureValidToken()

    let url = URL(string: "\(baseURL)/negotiations/\(negotiationId)/messages")!
    let request = try createAuthenticatedRequest(url: url)
    let (data, response) = try await URLSession.shared.data(for: request)

    try handleHTTPResponse(response)
    return try JSONDecoder().decode(HHMessagesResponse.self, from: data)
}

/// Sends a message in a negotiation
func sendMessage(negotiationId: String, text: String) async throws -> HHMessage {
    await ensureValidToken()

    let url = URL(string: "\(baseURL)/negotiations/\(negotiationId)/messages")!
    var request = try createAuthenticatedRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")

    let body = ["message": text]
    request.httpBody = try JSONEncoder().encode(body)

    let (data, response) = try await URLSession.shared.data(for: request)
    try handleHTTPResponse(response)
    return try JSONDecoder().decode(HHMessage.self, from: data)
}

/// Marks all messages as read in a negotiation
func markMessagesAsRead(negotiationId: String) async throws {
    await ensureValidToken()

    let url = URL(string: "\(baseURL)/negotiations/\(negotiationId)/messages/read")!
    var request = try createAuthenticatedRequest(url: url)
    request.httpMethod = "PUT"

    let (_, response) = try await URLSession.shared.data(for: request)
    try handleHTTPResponse(response)
}
```

### 2. Создать модели ответов HH.ru API

Создать файл `Models/HHMessages.swift`:

```swift
// MARK: - Negotiations Response
struct HHNegotiationsResponse: Codable {
    let items: [HHNegotiation]
    let found: Int
    let pages: Int
    let page: Int
    let perPage: Int

    enum CodingKeys: String, CodingKey {
        case items, found, pages, page
        case perPage = "per_page"
    }
}

struct HHNegotiation: Codable {
    let id: String
    let state: HHNegotiationState
    let createdAt: String
    let updatedAt: String
    let hasUpdates: Bool
    let vacancy: HHVacancyBrief
    let employer: HHEmployerBrief
    let messagesUrl: String

    enum CodingKeys: String, CodingKey {
        case id, state, vacancy, employer
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case hasUpdates = "has_updates"
        case messagesUrl = "messages_url"
    }
}

struct HHNegotiationState: Codable {
    let id: String
    let name: String
}

struct HHVacancyBrief: Codable {
    let id: String
    let name: String
    let url: String
}

struct HHEmployerBrief: Codable {
    let id: String
    let name: String
    let logoUrls: HHLogoUrls?

    enum CodingKeys: String, CodingKey {
        case id, name
        case logoUrls = "logo_urls"
    }
}

struct HHLogoUrls: Codable {
    let small: String?  // 90px
    let medium: String? // 240px

    enum CodingKeys: String, CodingKey {
        case small = "90"
        case medium = "240"
    }
}

// MARK: - Messages Response
struct HHMessagesResponse: Codable {
    let items: [HHMessage]
    let found: Int
}

struct HHMessage: Codable {
    let id: String
    let author: HHMessageAuthor
    let text: String
    let createdAt: String
    let readState: String

    enum CodingKeys: String, CodingKey {
        case id, author, text
        case createdAt = "created_at"
        case readState = "read_state"
    }
}

struct HHMessageAuthor: Codable {
    let id: String
    let participantType: String

    enum CodingKeys: String, CodingKey {
        case id
        case participantType = "participant_type"
    }
}
```

### 3. Создать адаптер для преобразования данных

Создать файл `Services/MessagesDataAdapter.swift`:

```swift
class MessagesDataAdapter {
    static let shared = MessagesDataAdapter()
    private init() {}

    /// Converts HH negotiations response to Chat models
    func convertNegotiations(_ negotiations: [HHNegotiation]) -> [Chat] {
        return negotiations.map { negotiation in
            // Parse last message date
            let dateFormatter = ISO8601DateFormatter()
            let lastMessageDate = dateFormatter.date(from: negotiation.updatedAt)

            // Get logo URL
            let logoUrl = negotiation.employer.logoUrls?.medium ?? negotiation.employer.logoUrls?.small

            return Chat(
                id: negotiation.id,
                vacancyId: negotiation.vacancy.id,
                vacancyName: negotiation.vacancy.name,
                employerName: negotiation.employer.name,
                employerLogoUrl: logoUrl,
                lastMessage: nil, // Need to fetch last message separately or parse from API
                lastMessageDate: lastMessageDate,
                unreadCount: negotiation.hasUpdates ? 1 : 0 // Simplified, API may provide exact count
            )
        }
    }

    /// Converts HH messages response to Message models
    func convertMessages(_ hhMessages: [HHMessage], chatId: String) -> [Message] {
        let dateFormatter = ISO8601DateFormatter()

        return hhMessages.compactMap { hhMessage in
            guard let createdAt = dateFormatter.date(from: hhMessage.createdAt) else {
                return nil
            }

            let authorType: MessageAuthorType = hhMessage.author.participantType == "applicant" ? .applicant : .employer
            let state: MessageState = hhMessage.readState == "read" ? .read : .unread

            return Message(
                id: hhMessage.id,
                chatId: chatId,
                text: hhMessage.text,
                authorId: hhMessage.author.id,
                authorType: authorType,
                createdAt: createdAt,
                state: state
            )
        }
    }
}
```

### 4. Обновить MessagesViewModel

Заменить mock-методы реальными вызовами API:

```swift
// В loadChats()
do {
    let response = try await apiService.loadNegotiations(page: 0, perPage: 50)
    let adapter = MessagesDataAdapter.shared
    self.chats = adapter.convertNegotiations(response.items)
    self.isLoading = false
} catch {
    self.errorMessage = error.localizedDescription
    self.isLoading = false
}

// В loadMessages(for:)
do {
    let response = try await apiService.loadMessages(negotiationId: chatId)
    let adapter = MessagesDataAdapter.shared
    self.messages[chatId] = adapter.convertMessages(response.items, chatId: chatId)
    self.isLoading = false
} catch {
    self.errorMessage = error.localizedDescription
    self.isLoading = false
}

// В sendMessage(chatId:text:)
do {
    let hhMessage = try await apiService.sendMessage(negotiationId: chatId, text: text)
    let adapter = MessagesDataAdapter.shared
    let newMessage = adapter.convertMessages([hhMessage], chatId: chatId).first!

    if self.messages[chatId] != nil {
        self.messages[chatId]?.append(newMessage)
    } else {
        self.messages[chatId] = [newMessage]
    }
} catch {
    self.errorMessage = error.localizedDescription
}

// В markAsRead(chatId:)
do {
    try await apiService.markMessagesAsRead(negotiationId: chatId)
    // Update local state
    if let index = chats.firstIndex(where: { $0.id == chatId }) {
        // Update chat to clear unread count
    }
} catch {
    print("Failed to mark as read: \(error)")
}
```

---

## 📊 Badge для непрочитанных сообщений

Badge с количеством непрочитанных сообщений уже реализован в `MainTabView.swift`:

```swift
.badge(messagesViewModel.totalUnreadCount > 0 ? messagesViewModel.totalUnreadCount : 0)
```

Когда API будет интегрирован, badge автоматически обновится на основе данных из `Chat.unreadCount`.

---

## 🔄 Обновление данных

### Real-time обновления (опционально)

Для получения новых сообщений в реальном времени можно реализовать:

1. **Polling** - периодический опрос API (каждые 10-30 секунд)
2. **WebSocket** - если HH.ru API поддерживает WebSocket для real-time обновлений
3. **Push notifications** - для уведомлений о новых сообщениях

---

## ✅ Чек-лист интеграции

- [ ] Создать модели HHMessages.swift
- [ ] Создать MessagesDataAdapter.swift
- [ ] Добавить методы в APIService.swift
- [ ] Обновить MessagesViewModel.loadChats()
- [ ] Обновить MessagesViewModel.loadMessages(for:)
- [ ] Обновить MessagesViewModel.sendMessage(chatId:text:)
- [ ] Обновить MessagesViewModel.markAsRead(chatId:)
- [ ] Протестировать загрузку чатов
- [ ] Протестировать загрузку сообщений
- [ ] Протестировать отправку сообщений
- [ ] Протестировать badge с непрочитанными

---

## 📚 Полезные ссылки

- [HH.ru API документация](https://github.com/hhru/api)
- [Раздел Negotiations](https://github.com/hhru/api/blob/master/docs/negotiations.md)
- [OAuth авторизация](https://github.com/hhru/api/blob/master/docs/authorization.md)

---

## 🐞 Известные ограничения

1. **Mock-данные**: В настоящее время используются моковые данные для демонстрации UI
2. **Отсутствие real-time**: Сообщения обновляются только при ручном обновлении (pull-to-refresh)
3. **Нет push-уведомлений**: Новые сообщения не приходят в виде уведомлений
4. **Упрощённый unread count**: Используется boolean `hasUpdates` вместо точного количества

---

Создано: 2025-12-08
