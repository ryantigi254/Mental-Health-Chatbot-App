import Foundation

final class AppPreferences: ObservableObject {
    enum Tone: String, CaseIterable, Identifiable, Codable {
        case friendly
        case assertive
        case comforting
        case reassuring
        case genZ
        
        var id: String { rawValue }
        
        var displayName: String {
            switch self {
            case .friendly: return "Friendly"
            case .assertive: return "Assertive"
            case .comforting: return "Comforting"
            case .reassuring: return "Reassuring"
            case .genZ: return "Gen Z"
            }
        }
    }
    
    enum Personality: String, CaseIterable, Identifiable, Codable {
        case therapist
        case lecturer
        case friend
        case coach
        
        var id: String { rawValue }
        
        var displayName: String {
            switch self {
            case .therapist: return "Therapist"
            case .lecturer: return "Lecturer"
            case .friend: return "Friend"
            case .coach: return "Coach"
            }
        }
    }
    
    @Published var memoryEnabled: Bool {
        didSet { store(memoryEnabled, forKey: .memoryEnabled) }
    }
    
    @Published var autoSaveChats: Bool {
        didSet { store(autoSaveChats, forKey: .autoSaveChats) }
    }
    
    @Published var preferredTone: Tone {
        didSet { store(preferredTone.rawValue, forKey: .preferredTone) }
    }
    
    @Published var preferredPersonality: Personality {
        didSet { store(preferredPersonality.rawValue, forKey: .preferredPersonality) }
    }
    
    @Published var preferredNotificationHour: Int {
        didSet { store(preferredNotificationHour, forKey: .preferredNotificationHour) }
    }
    
    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        memoryEnabled = userDefaults.object(forKey: Key.memoryEnabled.rawValue) as? Bool ?? true
        autoSaveChats = userDefaults.object(forKey: Key.autoSaveChats.rawValue) as? Bool ?? true
        if let rawTone = userDefaults.string(forKey: Key.preferredTone.rawValue), let tone = Tone(rawValue: rawTone) {
            preferredTone = tone
        } else {
            preferredTone = .friendly
        }
        if let rawPersonality = userDefaults.string(forKey: Key.preferredPersonality.rawValue),
           let personality = Personality(rawValue: rawPersonality) {
            preferredPersonality = personality
        } else {
            preferredPersonality = .therapist
        }
        preferredNotificationHour = userDefaults.object(forKey: Key.preferredNotificationHour.rawValue) as? Int ?? 9
    }
    
    private enum Key: String {
        case memoryEnabled
        case autoSaveChats
        case preferredTone
        case preferredPersonality
        case preferredNotificationHour
    }
    
    private let userDefaults: UserDefaults
    
    private func store(_ value: Any, forKey key: Key) {
        userDefaults.set(value, forKey: key.rawValue)
    }
}
