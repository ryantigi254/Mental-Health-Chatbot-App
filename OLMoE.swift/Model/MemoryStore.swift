import Foundation

actor MemoryStore {
    private let storageURL: URL
    private let maxMemories = 50
    private var items: [MemoryItem] = []

    init(filename: String = "memory-store.json") {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        storageURL = documents.appendingPathComponent(filename)
    }

    func load() throws {
        guard FileManager.default.fileExists(atPath: storageURL.path) else {
            items = []
            return
        }
        do {
            let data = try Data(contentsOf: storageURL)
            items = try JSONDecoder().decode([MemoryItem].self, from: data)
        } catch {
            throw MemoryStoreError.failedToLoad
        }
    }

    func all() -> [MemoryItem] {
        items.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            if lhs.updatedAt != rhs.updatedAt {
                return lhs.updatedAt > rhs.updatedAt
            }
            return lhs.category.rawValue < rhs.category.rawValue
        }
    }

    func upsert(_ item: MemoryItem) throws {
        var updatedItem = item
        updatedItem.updatedAt = Date()
        updatedItem.lastAccessedAt = Date()
        if let index = items.firstIndex(where: { $0.summary.caseInsensitiveCompare(updatedItem.summary) == .orderedSame }) {
            updatedItem.createdAt = items[index].createdAt
            updatedItem.isPinned = items[index].isPinned
            updatedItem.tags = Array(Set(items[index].tags + updatedItem.tags))
            items[index] = updatedItem
        } else {
            updatedItem.createdAt = Date()
            items.append(updatedItem)
        }
        pruneIfNeeded()
        try persist()
    }

    func updateAccess(for id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].lastAccessedAt = Date()
        try? persist()
    }

    func delete(id: UUID) throws {
        items.removeAll { $0.id == id }
        try persist()
    }

    func deleteAll() throws {
        items.removeAll()
        try persist()
    }

    func search(_ query: String) -> [MemoryItem] {
        let needle = query.lowercased()
        return items.filter { memory in
            memory.summary.lowercased().contains(needle) ||
            memory.tags.contains { $0.lowercased().contains(needle) }
        }
    }

    private func pruneIfNeeded() {
        guard items.count > maxMemories else { return }
        items.sort { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            if lhs.confidence != rhs.confidence {
                return lhs.confidence > rhs.confidence
            }
            return lhs.lastAccessedAt > rhs.lastAccessedAt
        }
        items = Array(items.prefix(maxMemories))
    }

    private func persist() throws {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(items)
            try data.write(to: storageURL, options: .atomic)
        } catch {
            throw MemoryStoreError.failedToWrite
        }
    }
}
