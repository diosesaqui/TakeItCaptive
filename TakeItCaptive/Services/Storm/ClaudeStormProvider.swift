import Foundation
import CaptiveCore

/// Claude writes the storm the player named (Storm mode), through the same
/// proxy as answers (`/proxy`, a Cloudflare Worker), as the `storm` request
/// type. No API key ships in the app; the proxy holds it, adds the storm
/// system prompt for the language, and rate-limits per device.
///
/// Sends exactly four things: the request type ("storm"), the storm text the
/// player named (trimmed, at most 300 characters), the language ("en"/"es")
/// and the anonymous random device id (`AnonymousDeviceID`, for rate limiting
/// only). Nothing else, ever: no thoughts, no settings, no history. The storm
/// text is sent for this one request and never stored, here or on the proxy.
///
/// Gets back `{status:"ok", storm_name, category, pairs:[{lie, verse_ref,
/// declaration}]}`, `{status:"crisis"}` or `{status:"declined"}`. Scripture
/// never comes back: `verse_ref` is a USFM reference ("JER 30:17") that the
/// app looks up in the bundled Bible. Any failure (offline, the 8-second
/// timeout, a rate limit, a bad response, a proxy not yet redeployed with the
/// storm type) throws or returns nil, and `StormEngine` plays a reviewed
/// library storm.
///
/// The endpoint is `ClaudeProxyAnswerProvider.configuredEndpoint`; with none
/// set this provider returns nil. App Privacy label: storm text is sent for
/// one storm and not stored.
struct ClaudeStormProvider: StormProvider {

    let endpoint: URL?
    let deviceID: String
    let timeout: TimeInterval
    let session: URLSession

    /// Longest storm text sent, in UTF-16 units; the proxy enforces the same
    /// limit (JavaScript string length).
    static let maxStormLength = 300

    init(endpoint: URL?, deviceID: String, timeout: TimeInterval = 8, session: URLSession = .shared) {
        self.endpoint = endpoint
        self.deviceID = deviceID
        self.timeout = timeout
        self.session = session
    }

    // MARK: - Wire format (must match proxy/src/index.ts)

    struct ProxyRequest: Encodable {
        let type: String
        let storm: String
        let language: String
        let deviceID: String
    }

    struct ProxyPair: Decodable {
        let lie: String?
        let verseRef: String?
        let declaration: String?

        enum CodingKeys: String, CodingKey {
            case lie
            case verseRef = "verse_ref"
            case declaration
        }
    }

    struct ProxyResponse: Decodable {
        let status: String
        let stormName: String?
        let category: String?
        let pairs: [ProxyPair]?

        enum CodingKeys: String, CodingKey {
            case status
            case stormName = "storm_name"
            case category
            case pairs
        }
    }

    // MARK: - StormProvider

    func writeStorm(for request: StormRequest) async throws -> StormReply? {
        guard let endpoint else { return nil }
        let storm = Self.clipped(request.stormText.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !storm.isEmpty else { return nil }

        var urlRequest = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
        urlRequest.httpBody = try JSONEncoder().encode(ProxyRequest(
            type: "storm",
            storm: storm,
            language: request.language.rawValue,
            deviceID: deviceID
        ))

        let (data, response) = try await session.data(for: urlRequest)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
        return Self.reply(from: try JSONDecoder().decode(ProxyResponse.self, from: data))
    }

    /// The first 300 characters, then trimmed further if emoji or other
    /// multi-unit characters would take it past 300 UTF-16 units.
    static func clipped(_ text: String) -> String {
        var clipped = String(text.prefix(maxStormLength))
        while clipped.utf16.count > maxStormLength {
            clipped.removeLast()
        }
        return clipped.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Nil for anything that is not a well-formed storm, crisis or decline, so
    /// the engine falls back to the library. Pairs with an unreadable verse
    /// reference or an empty line are dropped here; the engine checks the
    /// house rules on the rest and needs 4 valid pairs.
    static func reply(from decoded: ProxyResponse) -> StormReply? {
        switch decoded.status {
        case "crisis":
            return .crisis
        case "declined":
            return .declined
        case "ok":
            let pairs: [StormPair] = (decoded.pairs ?? []).compactMap { raw in
                guard let reference = raw.verseRef.flatMap({ VerseReference($0) }) else { return nil }
                let lie = raw.lie?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let declaration = raw.declaration?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !lie.isEmpty, !declaration.isEmpty else { return nil }
                return StormPair(lie: lie, reference: reference, declaration: declaration)
            }
            guard !pairs.isEmpty else { return nil }
            let name = decoded.stormName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return .written(name: name, category: decoded.category.flatMap { StormCategory(rawValue: $0) },
                            pairs: pairs)
        default:
            return nil
        }
    }
}
