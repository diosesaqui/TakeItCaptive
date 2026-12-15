import Foundation
import CaptiveCore

/// First in the answer chain: Claude writes the answer for the exact thought,
/// through our own server proxy (`/proxy`, a Cloudflare Worker). No API key
/// ships in the app; the proxy holds it, adds the system prompt for the
/// language, and rate-limits per device.
///
/// Sends the thought, the language ("en"/"es"), an anonymous random device
/// id (`AnonymousDeviceID`, for rate limiting only) and, for a sorted
/// thought, its verdict ("god", "mine", "not_mine"). Nothing else, ever: no
/// topics, no settings, no history. The proxy stores
/// and logs no thought text.
///
/// Gets back `{status:"ok", terrain, rebuke, declaration, reference}` or
/// `{status:"declined", message}`. Scripture never comes back: `reference` is
/// a USFM reference ("ISA 26:3") that the app looks up in the bundled Bible.
/// Any failure (offline, 8-second timeout, a rate limit, a bad response)
/// throws or returns nil, and `AnswerEngine` moves on to the reviewed library.
/// A decline is returned as `.declined`, and the engine shows no answer.
///
/// TODO(launch): deploy the proxy (see proxy/README.md) and set
/// CLAUDE_PROXY_URL in Config/Secrets.xcconfig. Until then
/// `configuredEndpoint` is nil, this provider returns nil, and every answer
/// comes from the library. App Privacy label: thought text is sent for one
/// answer and not stored.
struct ClaudeProxyAnswerProvider: AnswerProvider {

    let source: AnswerSource = .claude
    let endpoint: URL?
    let deviceID: String
    let timeout: TimeInterval
    let session: URLSession

    /// Spec: Claude gets 8 seconds, then the library answers.
    static let defaultTimeout: TimeInterval = 8

    init(endpoint: URL?, deviceID: String, timeout: TimeInterval = ClaudeProxyAnswerProvider.defaultTimeout,
         session: URLSession = .shared) {
        self.endpoint = endpoint
        self.deviceID = deviceID
        self.timeout = timeout
        self.session = session
    }

    /// `ClaudeProxyURL` from Info.plist (set from CLAUDE_PROXY_URL), or nil
    /// when it is missing, empty, an unexpanded build setting, or not https.
    static var configuredEndpoint: URL? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "ClaudeProxyURL") as? String else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains("$("),
              let url = URL(string: trimmed), url.scheme?.lowercased() == "https", url.host != nil else {
            return nil
        }
        return url
    }

    // MARK: - Wire format (must match proxy/src/index.ts)

    struct ProxyRequest: Encodable {
        let thought: String
        let language: String
        let deviceID: String
        /// `VoiceVerdict.rawValue`; left out when the thought was not sorted.
        let verdict: String?
    }

    struct ProxyResponse: Decodable {
        let status: String
        let terrain: String?
        let rebuke: String?
        let declaration: String?
        let reference: String?
        let message: String?
    }

    /// Longest thought sent; the proxy enforces the same limit.
    static let maxThoughtLength = 1000

    // MARK: - AnswerProvider

    func write(for request: AnswerRequest) async throws -> ProviderReply? {
        guard let endpoint else { return nil }
        let thought = request.thought.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !thought.isEmpty else { return nil }

        var urlRequest = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
        urlRequest.httpBody = try JSONEncoder().encode(ProxyRequest(
            thought: String(thought.prefix(Self.maxThoughtLength)),
            language: request.language.rawValue,
            deviceID: deviceID,
            verdict: request.verdict?.rawValue
        ))

        let (data, response) = try await session.data(for: urlRequest)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
        return Self.reply(from: try JSONDecoder().decode(ProxyResponse.self, from: data), language: request.language)
    }

    /// Nil for anything that is not a well-formed answer or decline, so the
    /// engine falls back. The reference may be unparseable: the engine then
    /// keeps Claude's rebuke and uses the library pair's verse and declaration.
    static func reply(from decoded: ProxyResponse, language: AppLanguage) -> ProviderReply? {
        switch decoded.status {
        case "declined":
            let message = decoded.message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return .declined(message: message.isEmpty ? defaultDeclinedMessage : message)
        case "ok":
            guard let raw = decoded.terrain, let terrain = Terrain(rawValue: raw) else { return nil }
            let rebuke = decoded.rebuke?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let declaration = decoded.declaration?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !rebuke.isEmpty || !declaration.isEmpty else { return nil }
            return .written(WrittenAnswer(terrain: terrain, rebuke: rebuke, declaration: declaration,
                                          reference: decoded.reference.flatMap { VerseReference($0) },
                                          language: language))
        default:
            return nil
        }
    }

    /// Shown when the proxy declines without a message of its own.
    static var defaultDeclinedMessage: String {
        String(localized: "This one isn't something we can write a declaration for. If someone could get hurt, please reach out to someone you trust or call 911.")
    }
}
