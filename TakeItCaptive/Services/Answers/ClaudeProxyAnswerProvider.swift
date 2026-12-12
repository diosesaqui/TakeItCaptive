import Foundation
import CaptiveCore

/// Second in the answer chain, for phones without Apple Intelligence: asks
/// Claude, through our own server proxy, to pick a pair. No API key ships in
/// the app; the proxy holds it (see `server/claude-proxy`).
///
/// Sends only the thought and the candidate pairs (id, topic, declaration),
/// never verse text and never anything that identifies the user. The proxy
/// stores nothing. Times out at 3 seconds; any failure returns nil or throws,
/// and `AnswerEngine` moves on to the curated library.
///
/// TODO(launch): deploy the proxy and set `ClaudeProxyURL` in Info.plist to
/// its full answer URL (for example `https://<worker>.workers.dev/v1/answer`)
/// before launch. Until then `configuredEndpoint` is nil and this provider
/// always returns nil. Update the App Privacy label: thought text is sent to
/// Claude for that one answer and not stored.
struct ClaudeProxyAnswerProvider: AnswerProvider {

    let source: AnswerSource = .claude
    let endpoint: URL?
    let timeout: TimeInterval
    let session: URLSession

    init(endpoint: URL?, timeout: TimeInterval = 3.0, session: URLSession = .shared) {
        self.endpoint = endpoint
        self.timeout = timeout
        self.session = session
    }

    /// `ClaudeProxyURL` from Info.plist, or nil when it is missing, empty, an
    /// unexpanded build setting, or not https.
    static var configuredEndpoint: URL? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "ClaudeProxyURL") as? String else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains("$("),
              let url = URL(string: trimmed), url.scheme?.lowercased() == "https", url.host != nil else {
            return nil
        }
        return url
    }

    // MARK: - Wire format (must match server/claude-proxy/src/index.ts)

    struct Candidate: Encodable {
        let id: String
        let topic: String
        let declaration: String
    }

    struct ProxyRequest: Encodable {
        let thought: String
        let candidates: [Candidate]
    }

    struct ProxyResponse: Decodable {
        let topic: String
        let pairID: String
        let tailoredDeclaration: String?
    }

    /// Longest thought sent; the proxy enforces the same limit.
    static let maxThoughtLength = 1000

    // MARK: - AnswerProvider

    func select(for request: AnswerRequest, from library: AnswerLibrary) async throws -> AnswerSelection? {
        guard let endpoint else { return nil }
        let thought = request.thought.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !thought.isEmpty else { return nil }

        let candidates = Self.candidates(for: request, from: library)
        guard !candidates.isEmpty else { return nil }

        var urlRequest = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
        urlRequest.httpBody = try JSONEncoder().encode(
            ProxyRequest(thought: String(thought.prefix(Self.maxThoughtLength)), candidates: candidates)
        )

        let (data, response) = try await session.data(for: urlRequest)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { return nil }

        let decoded = try JSONDecoder().decode(ProxyResponse.self, from: data)
        guard let topic = Topic(rawValue: decoded.topic),
              candidates.contains(where: { $0.id == decoded.pairID }) else {
            return nil
        }
        let tailored = decoded.tailoredDeclaration?.trimmingCharacters(in: .whitespacesAndNewlines)
        return AnswerSelection(topic: topic, pairID: decoded.pairID,
                               tailoredDeclaration: (tailored?.isEmpty ?? true) ? nil : tailored)
    }

    /// Every pair, minus those shown recently unless that would empty a topic.
    /// Ids, topics and declarations only: Scripture never leaves the device
    /// and never comes back from the model.
    static func candidates(for request: AnswerRequest, from library: AnswerLibrary) -> [Candidate] {
        var result: [Candidate] = []
        for topic in Topic.allCases {
            let inTopic = library.pairs(for: topic)
            let fresh = inTopic.filter { !request.excludedPairIDs.contains($0.id) }
            for pair in (fresh.isEmpty ? inTopic : fresh) {
                result.append(Candidate(id: pair.id, topic: pair.topic.rawValue, declaration: pair.declaration))
            }
        }
        return result
    }
}
