import Foundation

enum MemoryClassifierError: Error {
    case disabled
    case invalidResponse
    case decodingFailed
}

struct MemoryClassifierResult {
    let shouldRemember: Bool
    let category: MemoryCategory?
    let summary: String?
    let tags: [String]
    let confidence: Double
    let sensitivityFlag: Bool
}

protocol MemoryClassifierClient {
    func classify(message: String, assistantReply: String?) async throws -> MemoryClassifierResult
}

struct MemoryClassifierPayload: Encodable {
    let message: String
    let assistantReply: String?
    let currentDate: String
}

struct MemoryClassifierResponse: Decodable {
    let shouldRemember: Bool
    let category: String?
    let confidence: Double
    let sensitivityFlag: Bool
    let summary: String?
    let tags: [String]?

    enum CodingKeys: String, CodingKey {
        case shouldRemember = "should_remember"
        case category
        case confidence
        case sensitivityFlag = "sensitivity_flag"
        case summary
        case tags
    }
}

final class NetworkMemoryClassifierClient: MemoryClassifierClient {
    private let endpoint: URL
    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder
    private let apiKey: String?

    init(endpoint: URL, session: URLSession = .shared, apiKey: String? = nil) {
        self.endpoint = endpoint
        self.session = session
        self.decoder = JSONDecoder()
        self.encoder = JSONEncoder()
        self.apiKey = apiKey
    }

    func classify(message: String, assistantReply: String?) async throws -> MemoryClassifierResult {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let apiKey, !apiKey.isEmpty {
            request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        }

        let payload = MemoryClassifierPayload(
            message: message,
            assistantReply: assistantReply,
            currentDate: ISO8601DateFormatter().string(from: Date())
        )
        request.httpBody = try encoder.encode(payload)

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw MemoryClassifierError.invalidResponse
        }

        do {
            let output = try decoder.decode(MemoryClassifierResponse.self, from: data)
            return MemoryClassifierResult(
                shouldRemember: output.shouldRemember,
                category: output.category.flatMap(MemoryCategory.init(rawValue:)),
                summary: output.summary,
                tags: output.tags ?? [],
                confidence: output.confidence,
                sensitivityFlag: output.sensitivityFlag
            )
        } catch {
            throw MemoryClassifierError.decodingFailed
        }
    }

    @MainActor
    static func makeDefault() -> NetworkMemoryClassifierClient? {
        guard let urlString = Configuration.memoryClassifierURL,
              let url = URL(string: urlString), !urlString.isEmpty else {
            return nil
        }
        let key = Configuration.apiKey
        let sanitizedKey = key == "API_KEY_NOT_FOUND" ? nil : key
        return NetworkMemoryClassifierClient(endpoint: url, apiKey: sanitizedKey)
    }
}

@MainActor
final class PromptMemoryDetector: MemoryDetecting {
    private let client: MemoryClassifierClient
    private let fallback: MemoryDetecting

    init(client: MemoryClassifierClient, fallback: MemoryDetecting) {
        self.client = client
        self.fallback = fallback
    }

    func classify(message: String, assistantReply: String?) async -> MemoryCandidate? {
        do {
            let result = try await client.classify(message: message, assistantReply: assistantReply)
            guard result.shouldRemember,
                  result.sensitivityFlag == false else { return nil }

            guard let rawSummary = result.summary?.trimmingCharacters(in: .whitespacesAndNewlines),
                  rawSummary.isEmpty == false else {
                return await fallback.classify(message: message, assistantReply: assistantReply)
            }

            let confidence = max(0.0, min(1.0, result.confidence))
            guard confidence >= 0.6 else {
                return await fallback.classify(message: message, assistantReply: assistantReply)
            }

            let category = result.category ?? .other
            let tags = normalizedTags(from: result.tags, summary: rawSummary)

            let fragment = MemoryFragment(
                category: category,
                template: .freeform,
                values: ["summary": rawSummary],
                tags: tags,
                confidence: confidence,
                sourceText: rawSummary
            )

            return MemoryCandidate(
                category: category,
                summary: rawSummary,
                tags: tags,
                confidence: confidence,
                fragments: [fragment]
            )
        } catch {
            return await fallback.classify(message: message, assistantReply: assistantReply)
        }
    }

    private func normalizedTags(from tags: [String], summary: String) -> [String] {
        if tags.isEmpty {
            return fallbackTags(from: summary)
        }

        let cleaned = tags
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
        if cleaned.isEmpty {
            return fallbackTags(from: summary)
        }
        var seen: Set<String> = []
        var output: [String] = []
        for tag in cleaned {
            if !seen.contains(tag) {
                seen.insert(tag)
                output.append(tag)
            }
            if output.count == 6 { break }
        }
        return output
    }

    private func fallbackTags(from summary: String) -> [String] {
        let tokens = summary
            .lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
            .filter { $0.count > 2 }

        var seen: Set<String> = []
        var output: [String] = []
        for token in tokens {
            if !seen.contains(token) {
                seen.insert(token)
                output.append(token)
            }
            if output.count == 4 { break }
        }
        return output
    }
}
