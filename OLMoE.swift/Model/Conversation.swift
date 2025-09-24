import Foundation

struct Conversation: Identifiable, Codable {
    let id: UUID
    var topic: String
    var customTitle: String?
    var notes: String?
    var isPinned: Bool
    var createdAt: Date
    var updatedAt: Date
    var messages: [Chat]
    
    init(
        id: UUID = UUID(),
        topic: String,
        customTitle: String? = nil,
        notes: String? = nil,
        isPinned: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        messages: [Chat] = []
    ) {
        self.id = id
        self.topic = topic
        self.customTitle = customTitle
        self.notes = notes
        self.isPinned = isPinned
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.messages = messages
    }
    
    var displayTitle: String {
        let base = customTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        return base?.isEmpty == false ? base! : topic
    }
    
    var lastMessagePreview: String {
        messages.last?.content.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}

extension Conversation {
    private enum CodingKeys: String, CodingKey {
        case id, topic, customTitle, notes, isPinned, createdAt, updatedAt, messages
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedID = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        let decodedTopic = try container.decodeIfPresent(String.self, forKey: .topic) ?? "Untitled Conversation"
        let decodedTitle = try container.decodeIfPresent(String.self, forKey: .customTitle)
        let decodedNotes = try container.decodeIfPresent(String.self, forKey: .notes)
        let decodedPinned = try container.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        let decodedCreatedAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        let decodedUpdatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? decodedCreatedAt
        let decodedMessages = try container.decodeIfPresent([Chat].self, forKey: .messages) ?? []
        self.init(
            id: decodedID,
            topic: decodedTopic,
            customTitle: decodedTitle,
            notes: decodedNotes,
            isPinned: decodedPinned,
            createdAt: decodedCreatedAt,
            updatedAt: decodedUpdatedAt,
            messages: decodedMessages
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(topic, forKey: .topic)
        try container.encodeIfPresent(customTitle, forKey: .customTitle)
        try container.encodeIfPresent(notes, forKey: .notes)
        try container.encode(isPinned, forKey: .isPinned)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encode(messages, forKey: .messages)
    }
}

@MainActor
final class ConversationStore: ObservableObject {
    @Published private(set) var conversations: [Conversation] = []
    @Published var activeConversationID: UUID?
    
    private let storageKey = "conversation_store_v1"
    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
    
    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
    
    init() {
        load()
    }
    
    func setActiveConversation(_ conversation: Conversation?) {
        activeConversationID = conversation?.id
    }
    
    func clearActiveConversation() {
        activeConversationID = nil
    }
    
    func conversation(for id: UUID) -> Conversation? {
        conversations.first { $0.id == id }
    }
    
    func startConversation(firstMessage: String, history: [Chat]) -> UUID {
        let topic = Self.deriveTopic(from: firstMessage)
        let now = Date()
        let conversation = Conversation(
            id: UUID(),
            topic: topic,
            customTitle: nil,
            notes: nil,
            isPinned: false,
            createdAt: now,
            updatedAt: now,
            messages: history
        )
        conversations.append(conversation)
        reorderConversations()
        activeConversationID = conversation.id
        persist()
        return conversation.id
    }
    
    func updateConversation(id: UUID, history: [Chat]) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].messages = history
        conversations[index].updatedAt = Date()
        if let firstUserMessage = history.first(where: { $0.role == .user }) {
            conversations[index].topic = Self.deriveTopic(from: firstUserMessage.content)
        }
        reorderConversations()
        persist()
    }
    
    func deleteConversation(_ conversation: Conversation) {
        conversations.removeAll { $0.id == conversation.id }
        if activeConversationID == conversation.id {
            activeConversationID = nil
        }
        reorderConversations()
        persist()
    }
    
    func togglePinned(_ conversation: Conversation) {
        guard let index = conversations.firstIndex(where: { $0.id == conversation.id }) else { return }
        conversations[index].isPinned.toggle()
        conversations[index].updatedAt = Date()
        reorderConversations()
        persist()
    }
    
    func updateTitle(for conversation: Conversation, title: String) {
        guard let index = conversations.firstIndex(where: { $0.id == conversation.id }) else { return }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        conversations[index].customTitle = trimmed.isEmpty ? nil : trimmed
        conversations[index].updatedAt = Date()
        reorderConversations()
        persist()
    }
    
    func updateNotes(for conversation: Conversation, notes: String) {
        guard let index = conversations.firstIndex(where: { $0.id == conversation.id }) else { return }
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        conversations[index].notes = trimmed.isEmpty ? nil : trimmed
        conversations[index].updatedAt = Date()
        persist()
    }
    
    func clearAll() {
        conversations.removeAll()
        activeConversationID = nil
        persist()
    }
    
    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else { return }
        do {
            conversations = try decoder.decode([Conversation].self, from: data)
            reorderConversations()
        } catch {
            conversations = []
        }
    }
    
    private func persist() {
        do {
            let data = try encoder.encode(conversations)
            UserDefaults.standard.set(data, forKey: storageKey)
        } catch {
            // Intentionally left empty to avoid crashing on persistence failures
        }
    }
    
    private func reorderConversations() {
        conversations.sort { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            return lhs.updatedAt > rhs.updatedAt
        }
    }
    
    private static func deriveTopic(from message: String) -> String {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Untitled Conversation" }
        let delimiters = CharacterSet(charactersIn: ".!?\n")
        let firstSentence = trimmed.components(separatedBy: delimiters).first ?? trimmed
        let words = firstSentence.split(separator: " ").prefix(6)
        guard !words.isEmpty else { return "Untitled Conversation" }
        let topic = words.joined(separator: " ")
        let formatted = topic.prefix(1).uppercased() + topic.dropFirst()
        return formatted.isEmpty ? "Untitled Conversation" : formatted
    }
}
