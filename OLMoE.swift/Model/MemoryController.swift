import Foundation
import Combine

@MainActor
final class MemoryController: ObservableObject {
    @Published private(set) var memories: [MemoryItem] = []
    @Published private(set) var lastError: MemoryStoreError?

    private let store: MemoryStore

    init(store: MemoryStore = MemoryStore()) {
        self.store = store
        Task { await bootstrap() }
    }

    func refresh() async {
        let allMemories = await store.all()
        memories = allMemories
    }

    @discardableResult
    func add(candidate: MemoryCandidate, sourceMessageID: UUID? = nil) async -> MemoryItem? {
        let inserted = await add(
            fragments: candidate.fragments,
            sourceMessageID: sourceMessageID,
            fallbackSummary: candidate.summary,
            fallbackCategory: candidate.category,
            fallbackTags: candidate.tags,
            fallbackConfidence: candidate.confidence
        )
        return inserted.first
    }

    @discardableResult
    func add(fragments: [MemoryFragment],
             sourceMessageID: UUID? = nil,
             fallbackSummary: String? = nil,
             fallbackCategory: MemoryCategory = .other,
             fallbackTags: [String] = [],
             fallbackConfidence: Double = 0.7) async -> [MemoryItem] {
        guard !fragments.isEmpty || (fallbackSummary?.isEmpty == false) else { return [] }

        var saved: [MemoryItem] = []
        var existingSummaries = Set(memories.map { $0.summary.normalizedKey })
        let now = Date()

        for fragment in fragments {
            let summary = MemoryPipeline.shared.summary(for: fragment)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !summary.isEmpty else { continue }

            let key = summary.normalizedKey
            guard !existingSummaries.contains(key) else { continue }

            existingSummaries.insert(key)
            let item = MemoryItem(
                category: fragment.category,
                summary: summary,
                tags: fragment.tags,
                sourceMessageID: sourceMessageID,
                createdAt: now,
                lastAccessedAt: now,
                updatedAt: now,
                confidence: fragment.confidence
            )
            if let stored = await add(item) {
                saved.append(stored)
                existingSummaries.insert(stored.summary.normalizedKey)
            }
        }

        if saved.isEmpty,
           let fallback = fallbackSummary?.trimmingCharacters(in: .whitespacesAndNewlines),
           !fallback.isEmpty {
            let key = fallback.normalizedKey
            if !existingSummaries.contains(key) {
                existingSummaries.insert(key)
                let tags = fallbackTags.isEmpty ? fallback.derivedTags(limit: 4) : fallbackTags
                let item = MemoryItem(
                    category: fallbackCategory,
                    summary: fallback,
                    tags: tags,
                    sourceMessageID: sourceMessageID,
                    createdAt: now,
                    lastAccessedAt: now,
                    updatedAt: now,
                    confidence: fallbackConfidence
                )
                if let stored = await add(item) {
                    saved.append(stored)
                }
            }
        }

        return saved
    }

    @discardableResult
    func add(_ item: MemoryItem) async -> MemoryItem? {
        do {
            try await store.upsert(item)
            await refresh()
            return memories.first(where: { $0.id == item.id })
        } catch {
            lastError = .failedToWrite
            return nil
        }
    }

    func delete(id: UUID) async {
        do {
            try await store.delete(id: id)
            await refresh()
        } catch {
            lastError = .failedToWrite
        }
    }

    func clearAll() async {
        do {
            try await store.deleteAll()
            await refresh()
        } catch {
            lastError = .failedToWrite
        }
    }

    func search(_ query: String) async -> [MemoryItem] {
        await store.search(query)
    }

    func markAccessed(id: UUID) async {
        await store.updateAccess(for: id)
        await refresh()
    }

    func alwaysInjectedMemories() -> [MemoryItem] {
        memories.filter { memory in
            switch memory.category {
            case .profile:
                return memory.summary.lowercased().contains("pronoun") || memory.tags.contains { $0.lowercased() == "pronouns" }
            case .personaFeedback:
                return true
            default:
                return false
            }
        }
    }

    private func bootstrap() async {
        do {
            try await store.load()
            await refresh()
        } catch {
            lastError = .failedToLoad
            memories = []
        }
    }
}

private extension String {
    var normalizedKey: String {
        trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    func derivedTags(limit: Int) -> [String] {
        var collected: [String] = []
        for token in self
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map({ $0.lowercased() })
            .filter({ $0.count > 2 }) {
            collected.append(String(token))
            if collected.count >= limit { break }
        }
        return collected
    }
}
