import Foundation
import SwiftUI

struct JournalEntry: Identifiable, Codable {
    let id: UUID
    var mood: JournalMood
    var text: String
    var createdAt: Date
    
    init(id: UUID = UUID(), mood: JournalMood, text: String, createdAt: Date = Date()) {
        self.id = id
        self.mood = mood
        self.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        self.createdAt = createdAt
    }
}

enum JournalMood: String, CaseIterable, Codable, Identifiable {
    case calm
    case grateful
    case anxious
    case overwhelmed
    case hopeful
    case low
    
    var id: String { rawValue }
    
    var title: String {
        switch self {
        case .calm: return "Calm"
        case .grateful: return "Grateful"
        case .anxious: return "Anxious"
        case .overwhelmed: return "Overwhelmed"
        case .hopeful: return "Hopeful"
        case .low: return "Low"
        }
    }
    
    var symbolName: String {
        switch self {
        case .calm: return "leaf.fill"
        case .grateful: return "hands.sparkles.fill"
        case .anxious: return "cloud.bolt.rain.fill"
        case .overwhelmed: return "waveform.path.ecg"
        case .hopeful: return "sun.max.fill"
        case .low: return "moon.zzz.fill"
        }
    }
    
    var accentColor: Color {
        switch self {
        case .calm:
            return Color(hex: "8FB6D6")
        case .grateful:
            return Color(hex: "F7A072")
        case .anxious:
            return Color(hex: "FF6F91")
        case .overwhelmed:
            return Color(hex: "9B5DE5")
        case .hopeful:
            return Color(hex: "6BCB77")
        case .low:
            return Color(hex: "4D4C7D")
        }
    }
}

final class JournalStore: ObservableObject {
    @Published private(set) var entries: [JournalEntry] = []
    
    private let storageKey = "journal_entries_v1"
    private var encoder: JSONEncoder { 
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
    
    private var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
    
    init() {
        loadEntries()
    }
    
    func addEntry(mood: JournalMood, text: String) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        let entry = JournalEntry(mood: mood, text: cleaned)
        entries.insert(entry, at: 0)
        saveEntries()
    }
    
    func deleteEntry(_ entry: JournalEntry) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries.remove(at: index)
        saveEntries()
    }
    
    private func loadEntries() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else { return }
        do {
            let decoded = try decoder.decode([JournalEntry].self, from: data)
            entries = decoded.sorted { $0.createdAt > $1.createdAt }
        } catch {
            // If decoding fails, start fresh
            entries = []
        }
    }
    
    private func saveEntries() {
        do {
            let data = try encoder.encode(entries)
            UserDefaults.standard.set(data, forKey: storageKey)
        } catch {
            // Intentionally left empty to avoid crashing on a save error
        }
    }
}
