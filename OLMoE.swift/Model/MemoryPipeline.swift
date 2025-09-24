import Foundation

enum MemoryTemplate: String, Codable {
    case preferredName
    case pronouns
    case formatPreference
    case toneFeedback
    case project
    case schedule
    case freeform
}

struct MemoryFragment {
    let category: MemoryCategory
    let template: MemoryTemplate
    let values: [String: String]
    let tags: [String]
    let confidence: Double
    let sourceText: String
}

struct MemoryCandidate {
    let category: MemoryCategory
    let summary: String
    let tags: [String]
    let confidence: Double
    let fragments: [MemoryFragment]
}

final class MemoryPipeline {
    static let shared = MemoryPipeline()

    private init() {}

    func candidate(from message: String, assistantReply: String? = nil) -> MemoryCandidate? {
        let fragments = fragments(from: message, assistantReply: assistantReply)
        guard !fragments.isEmpty else { return nil }

        let combinedSummary = fragments
            .map { summary(for: $0) }
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let category = fragments.first?.category ?? .other
        let confidence = fragments.map { $0.confidence }.max() ?? 0.7
        let uniqueTags = Array(Set(fragments.flatMap { $0.tags }))
        let tags = Array(uniqueTags.prefix(8))

        return MemoryCandidate(
            category: category,
            summary: combinedSummary.isEmpty ? fragments.first?.sourceText ?? message : combinedSummary,
            tags: tags,
            confidence: confidence,
            fragments: fragments
        )
    }

    func fragments(from message: String, assistantReply: String? = nil) -> [MemoryFragment] {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 10 else { return [] }
        guard !containsOptOut(in: trimmed), !containsSensitiveInformation(in: trimmed) else { return [] }

        var output: [MemoryFragment] = []
        output.append(contentsOf: extractPreferredName(from: trimmed))
        output.append(contentsOf: extractPronouns(from: trimmed))
        output.append(contentsOf: extractFormatPreference(from: trimmed))
        output.append(contentsOf: extractToneFeedback(from: trimmed))
        return output
    }

    // MARK: - Summary Rendering
    func summary(for fragment: MemoryFragment) -> String {
        switch fragment.template {
        case .preferredName:
            let name = fragment.values["name"] ?? ""
            return "User name is \(name)."
        case .pronouns:
            let pronouns = fragment.values["pronouns"] ?? ""
            return "User pronouns are \(pronouns)."
        case .formatPreference:
            let format = fragment.values["format"] ?? "their preferred style"
            return "User prefers replies formatted as \(format)."
        case .toneFeedback:
            let tone = fragment.values["tone"] ?? "a different tone"
            return "User wants the assistant to sound \(tone)."
        case .project, .schedule:
            return fragment.sourceText
        case .freeform:
            return fragment.values["summary"] ?? fragment.sourceText
        }
    }

    // MARK: - Extraction Helpers
    private func extractPreferredName(from message: String) -> [MemoryFragment] {
        let patterns = [
            #"\b(?:i\s+go\s+by|call\s+me|my\s+name\s+is|name's)\s+([A-Za-z][A-Za-z\s'\-]{1,40})"#,
            #"\bi'm\s+([A-Za-z][A-Za-z\s'\-]{1,40})"#
        ]

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            let matches = regex.matches(in: message, range: NSRange(message.startIndex..<message.endIndex, in: message))
            if let match = matches.first, let range = Range(match.range(at: 1), in: message) {
                let rawName = message[range].trimmingCharacters(in: .whitespacesAndNewlines)
                let name = rawName.replacingOccurrences(of: "\"", with: "").trimmingCharacters(in: .punctuationCharacters)
                guard !name.isEmpty else { continue }
                return [MemoryFragment(
                    category: .profile,
                    template: .preferredName,
                    values: ["name": name],
                    tags: ["name", name.lowercased()],
                    confidence: 0.8,
                    sourceText: message
                )]
            }
        }
        return []
    }

    private func extractPronouns(from message: String) -> [MemoryFragment] {
        let lowercased = message.lowercased()
        guard lowercased.contains("pronoun") else { return [] }

        let regexes = [
            #"pronouns?\s*(?:are|:)\s*([^\.\n]+)"#,
            #"use\s*([A-Za-z/ ,]+)\s*pronouns"#
        ]

        var pronounTokens: [String] = []
        for pattern in regexes {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            let matches = regex.matches(in: message, range: NSRange(message.startIndex..<message.endIndex, in: message))
            if let match = matches.first, let range = Range(match.range(at: 1), in: message) {
                let fragment = message[range]
                pronounTokens = fragment
                    .split(whereSeparator: { "/,;".contains($0) || $0.isWhitespace })
                    .map { $0.trimmingCharacters(in: .punctuationCharacters).lowercased() }
                    .filter { !$0.isEmpty }
                break
            }
        }

        if pronounTokens.isEmpty, let range = lowercased.range(of: "pronouns") {
            let tail = message[range.upperBound...]
            pronounTokens = tail
                .split(separator: " ")
                .prefix(4)
                .map { $0.trimmingCharacters(in: .punctuationCharacters).lowercased() }
                .filter { !$0.isEmpty }
        }

        let knownPronouns = Set(["he", "him", "his", "she", "her", "hers", "they", "them", "their", "theirs", "xe", "xim", "xir"])
        let filtered = pronounTokens.filter { knownPronouns.contains($0) }
        guard !filtered.isEmpty else { return [] }

        let formatted = filtered
            .chunked(into: 2)
            .map { $0.joined(separator: "/") }
            .joined(separator: ", ")

        return [MemoryFragment(
            category: .profile,
            template: .pronouns,
            values: ["pronouns": formatted],
            tags: ["pronouns"] + filtered,
            confidence: 0.78,
            sourceText: message
        )]
    }

    private func extractFormatPreference(from message: String) -> [MemoryFragment] {
        let lower = message.lowercased()
        let formatKeywords: [(key: String, aliases: [String])] = [
            ("bullet points", ["bullet", "bullet point", "bullets"]),
            ("short answers", ["short", "concise"]),
            ("detailed answers", ["detailed", "in-depth", "thorough"]),
            ("summaries", ["summary", "summaries"])
        ]

        guard ["prefer", "please", "would love", "i like", "i'd like"].contains(where: { lower.contains($0) }) else {
            return []
        }

        for (format, aliases) in formatKeywords where aliases.contains(where: { lower.contains($0) }) {
            return [MemoryFragment(
                category: .preferences,
                template: .formatPreference,
                values: ["format": format],
                tags: ["preference", format.replacingOccurrences(of: " ", with: "-")],
                confidence: 0.74,
                sourceText: message
            )]
        }
        return []
    }

    private func extractToneFeedback(from message: String) -> [MemoryFragment] {
        let pattern = #"(?:be\s+(?:more|less)\s+|keep\s+it\s+|sound\s+)([A-Za-z ]{3,30})"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        let matches = regex.matches(in: message, range: NSRange(message.startIndex..<message.endIndex, in: message))
        guard let match = matches.first, let range = Range(match.range(at: 1), in: message) else { return [] }

        let tonePhrase = message[range]
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: .punctuationCharacters)
        guard !tonePhrase.isEmpty else { return [] }

        return [MemoryFragment(
            category: .personaFeedback,
            template: .toneFeedback,
            values: ["tone": tonePhrase],
            tags: ["tone"] + tonePhrase.lowercased().split(separator: " ").map(String.init),
            confidence: 0.72,
            sourceText: message
        )]
    }

    // MARK: - Guardrails
    private func containsOptOut(in text: String) -> Bool {
        let lowercased = text.lowercased()
        return lowercased.contains("don't remember") ||
            lowercased.contains("do not remember") ||
            lowercased.contains("forget this")
    }

    private func containsSensitiveInformation(in text: String) -> Bool {
        let patterns = [
            #"[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}"#,   // Email
            #"\+?[0-9][0-9\- ]{6,}"#,                    // Phone-like
            #"(?:(?:\d[ -]*?){13,19})"#                   // Long digit sequences (credit cards etc)
        ]
        let lowercased = text.lowercased()
        if lowercased.contains("password") || lowercased.contains("ssn") || lowercased.contains("social security") {
            return true
        }
        return patterns.contains { pattern in
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return false }
            return regex.firstMatch(in: text, range: NSRange(text.startIndex..<text.endIndex, in: text)) != nil
        }
    }
}

private extension Array where Element == String {
    func chunked(into size: Int) -> [[String]] {
        guard size > 0 else { return [] }
        var result: [[String]] = []
        var index = 0
        while index < count {
            let end = Swift.min(index + size, count)
            result.append(Array(self[index..<end]))
            index = end
        }
        return result
    }
}
