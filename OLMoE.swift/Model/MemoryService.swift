import Foundation

@MainActor
protocol MemoryDetecting {
    func classify(message: String, assistantReply: String?) async -> MemoryCandidate?
}

final class HeuristicMemoryDetector: MemoryDetecting {
    private let pipeline = MemoryPipeline.shared

    func classify(message: String, assistantReply: String?) async -> MemoryCandidate? {
        pipeline.candidate(from: message, assistantReply: assistantReply)
    }
}

@MainActor
final class MemoryService: ObservableObject {
    private let detector: MemoryDetecting
    private let controller: MemoryController
    private let preferences: AppPreferences

    init(detector: MemoryDetecting? = nil,
         controller: MemoryController,
         preferences: AppPreferences) {
        if let detector {
            self.detector = detector
        } else if let client = NetworkMemoryClassifierClient.makeDefault() {
            self.detector = PromptMemoryDetector(client: client, fallback: HeuristicMemoryDetector())
        } else {
            self.detector = HeuristicMemoryDetector()
        }
        self.controller = controller
        self.preferences = preferences
    }

    func processTurn(userMessage: String, assistantReply: String?, sourceMessageID: UUID? = nil) async -> [MemoryItem] {
        guard preferences.memoryEnabled, preferences.autoSaveChats else { return [] }
        guard let candidate = await detector.classify(message: userMessage, assistantReply: assistantReply) else { return [] }
        return await controller.add(
            fragments: candidate.fragments,
            sourceMessageID: sourceMessageID,
            fallbackSummary: candidate.summary,
            fallbackCategory: candidate.category,
            fallbackTags: candidate.tags,
            fallbackConfidence: candidate.confidence
        )
    }

    func memoriesForPrompt(matching message: String? = nil, limit: Int = 6) async -> [MemoryItem] {
        guard preferences.memoryEnabled else { return [] }
        let all = controller.memories
        let ordered: [MemoryItem]

        if let message, !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            ordered = rankMemories(all, against: message)
        } else {
            ordered = all
        }

        let always = controller.alwaysInjectedMemories()
        let alwaysIDs = Set(always.map { $0.id })
        let desiredCount = max(limit, always.count)

        var combined: [MemoryItem] = []
        combined.append(contentsOf: always)

        for memory in ordered where !alwaysIDs.contains(memory.id) {
            combined.append(memory)
            if combined.count >= desiredCount { break }
        }

        var delivered: [MemoryItem] = []
        var seen: Set<UUID> = []
        for memory in combined {
            guard !seen.contains(memory.id) else { continue }
            delivered.append(memory)
            seen.insert(memory.id)
            if delivered.count >= desiredCount { break }
        }

        let markIDs = Set(delivered.map { $0.id })
        for id in markIDs {
            await controller.markAccessed(id: id)
        }

        return delivered
    }

    // MARK: - Relevance Ranking
    private func rankMemories(_ memories: [MemoryItem], against message: String) -> [MemoryItem] {
        let messageTokens = tokenSet(from: message)
        guard !messageTokens.isEmpty else { return memories }

        var documentFrequency: [String: Int] = [:]
        for item in memories {
            var tokens = tokenSet(from: item.summary)
            tokens.formUnion(item.tags.map { $0.lowercased() })
            for token in tokens {
                documentFrequency[token, default: 0] += 1
            }
        }

        let totalDocs = max(1, memories.count)

        func idf(for token: String) -> Double {
            let docsWithToken = Double(documentFrequency[token, default: 0])
            return log((Double(totalDocs) + 1.0) / (docsWithToken + 1.0)) + 1.0
        }

        func tfidfScore(for item: MemoryItem) -> Double {
            var tokens = tokenizeWords(item.summary)
            tokens.append(contentsOf: item.tags.map { $0.lowercased() })
            guard !tokens.isEmpty else { return 0 }

            var termCounts: [String: Int] = [:]
            for token in tokens {
                termCounts[token, default: 0] += 1
            }

            var score = 0.0
            for token in messageTokens {
                guard let count = termCounts[token] else { continue }
                let tf = Double(count) / Double(tokens.count)
                score += tf * idf(for: token)
            }

            let recencyBoost = item.updatedAt.timeIntervalSince1970 * 1e-9
            let weighted = score * categoryWeight(for: item.category)
            return weighted + recencyBoost
        }

        return memories
            .map { ($0, tfidfScore(for: $0)) }
            .sorted { lhs, rhs in
                if lhs.1 == rhs.1 {
                    return lhs.0.updatedAt > rhs.0.updatedAt
                }
                return lhs.1 > rhs.1
            }
            .map { $0.0 }
    }

    private func categoryWeight(for category: MemoryCategory) -> Double {
        switch category {
        case .preferences: return 1.5
        case .personaFeedback: return 1.4
        case .profile: return 1.3
        case .projects, .schedule: return 1.1
        default: return 1.0
        }
    }

    private func tokenizeWords(_ text: String) -> [String] {
        text
            .lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
            .filter { $0.count > 2 }
    }

    private func tokenSet(from text: String) -> Set<String> {
        Set(tokenizeWords(text))
    }
}
