import Foundation

enum MemoryCategory: String, Codable, CaseIterable, Identifiable {
    case profile
    case preferences
    case projects
    case wellbeingGoals = "wellbeing_goals"
    case schedule
    case personaFeedback = "persona_feedback"
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .profile: return "Profile"
        case .preferences: return "Preferences"
        case .projects: return "Projects"
        case .wellbeingGoals: return "Wellbeing"
        case .schedule: return "Schedule"
        case .personaFeedback: return "Persona Feedback"
        case .other: return "Other"
        }
    }

}

struct MemoryItem: Identifiable, Codable, Equatable {
    let id: UUID
    var category: MemoryCategory
    var summary: String
    var tags: [String]
    var sourceMessageID: UUID?
    var createdAt: Date
    var lastAccessedAt: Date
    var updatedAt: Date
    var confidence: Double
    var isPinned: Bool

    init(
        id: UUID = UUID(),
        category: MemoryCategory,
        summary: String,
        tags: [String] = [],
        sourceMessageID: UUID? = nil,
        createdAt: Date = Date(),
        lastAccessedAt: Date = Date(),
        updatedAt: Date = Date(),
        confidence: Double = 0.8,
        isPinned: Bool = false
    ) {
        self.id = id
        self.category = category
        self.summary = summary
        self.tags = tags
        self.sourceMessageID = sourceMessageID
        self.createdAt = createdAt
        self.lastAccessedAt = lastAccessedAt
        self.updatedAt = updatedAt
        self.confidence = confidence
        self.isPinned = isPinned
    }
}

enum MemoryStoreError: Error {
    case failedToLoad
    case failedToWrite
}
