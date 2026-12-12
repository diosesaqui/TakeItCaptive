import Foundation

// MARK: - Providers

/// What the player named, for Claude to write a storm for.
public struct StormRequest: Equatable, Sendable {
    /// "My son is sick", "Bills are due Friday". Sent to the proxy for this
    /// one request, never stored.
    public let stormText: String
    public let language: AppLanguage
    /// The library storm to fall back to.
    public let fallbackCategory: StormCategory

    public init(stormText: String, language: AppLanguage, fallbackCategory: StormCategory) {
        self.stormText = stormText
        self.language = language
        self.fallbackCategory = fallbackCategory
    }
}

public enum StormReply: Equatable, Sendable {
    case written(name: String, category: StormCategory?, pairs: [StormPair])
    /// Claude flagged self-harm, suicide or abuse: no game, the crisis screen.
    case crisis
    /// Off-topic or abusive input: the app offers the library storms.
    case declined
}

/// One way to write a storm. The app's `ClaudeStormProvider` posts the new
/// `storm` request type to the existing proxy.
public protocol StormProvider: Sendable {
    /// Nil or a throw means unavailable: the engine uses the library.
    func writeStorm(for request: StormRequest) async throws -> StormReply?
}

// MARK: - Engine

public enum StormOutcome: Equatable, Sendable {
    case ready(StormScript)
    case crisis
    /// Claude would not write this storm. Offer the library storms.
    case declined
}

/// Claude first, then the reviewed library, inside one 8-second deadline. A
/// round never fails: anything short of 4 valid pairs plays a library storm.
/// The app runs `SafetyChecking` on the storm text before calling this.
public struct StormEngine: Sendable {

    public let library: StormLibrary
    public let providers: [StormProvider]
    public let verses: VerseLookup
    public let deadline: TimeInterval

    /// "Used ... when Claude takes longer than 8 seconds."
    public static let defaultDeadline: TimeInterval = 8.5

    public init(library: StormLibrary, providers: [StormProvider], verses: VerseLookup,
                deadline: TimeInterval = StormEngine.defaultDeadline) {
        self.library = library
        self.providers = providers
        self.verses = verses
        self.deadline = deadline
    }

    /// A storm for what the player named.
    public func storm(for request: StormRequest, avoiding: Set<String> = []) async -> StormOutcome {
        let providers = self.providers
        let reply: StormReply? = await AnswerEngine.withDeadline(deadline) {
            for provider in providers {
                if Task.isCancelled { return nil }
                guard let reply = try? await provider.writeStorm(for: request) else { continue }
                return reply
            }
            return nil
        }
        switch reply {
        case .crisis?:
            return .crisis
        case .declined?:
            return .declined
        case let .written(name, category, pairs)?:
            let valid = StormHouseRules.validPairs(pairs, language: request.language, verses: verses)
            if valid.count >= StormRules.pairRange.lowerBound {
                let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                let stormCategory = category ?? request.fallbackCategory
                return .ready(StormScript(
                    name: trimmedName.isEmpty ? library.name(of: stormCategory, language: request.language) : String(trimmedName.prefix(40)),
                    category: stormCategory, language: request.language, source: .claude, pairs: valid))
            }
            return libraryStorm(request.fallbackCategory, language: request.language, avoiding: avoiding)
        case nil:
            return libraryStorm(request.fallbackCategory, language: request.language, avoiding: avoiding)
        }
    }

    /// A library storm. Falls back to Fear, then any storm, so a packaging
    /// slip still plays.
    public func libraryStorm(_ category: StormCategory, language: AppLanguage,
                             avoiding: Set<String> = []) -> StormOutcome {
        let order = [category, .fear] + StormCategory.allCases
        for candidate in order {
            if let script = library.script(for: candidate, language: language, avoiding: avoiding) {
                return .ready(script)
            }
        }
        return .ready(StormEngine.builtInStorm(language))
    }

    /// The cards for a script, verses looked up in the bundled Bible. A pair
    /// whose verse is missing is left out.
    public func cards(for script: StormScript) -> [StormCard] {
        var cards: [StormCard] = []
        for pair in script.pairs {
            guard let text = verses.verseText(for: pair.reference, language: script.language) else { continue }
            cards.append(StormCard(id: cards.count, lie: pair.lie, declaration: pair.declaration,
                                   reference: pair.reference, verseText: text,
                                   referenceDisplay: verses.displayReference(pair.reference, language: script.language),
                                   translation: verses.translationCode(for: script.language)))
        }
        return cards
    }

    /// Only for an empty library (a packaging error): four reviewed lines.
    public static func builtInStorm(_ language: AppLanguage) -> StormScript {
        func ref(_ s: String) -> VerseReference { VerseReference(s)! }
        let pairs: [StormPair]
        switch language {
        case .en:
            pairs = [
                StormPair(lie: "You'll never get out of this.", reference: ref("ISA 41:10"),
                          declaration: "God is with me and He holds me up with His righteous right hand."),
                StormPair(lie: "You are on your own.", reference: ref("DEU 31:6"),
                          declaration: "I am strong and courageous, because the Lord my God goes with me."),
                StormPair(lie: "This fear will always win.", reference: ref("2TI 1:7"),
                          declaration: "I have a spirit of power, of love and of a sound mind."),
                StormPair(lie: "There is no peace for you.", reference: ref("JHN 14:27"),
                          declaration: "Jesus gives me His peace, so my heart is not troubled or afraid."),
            ]
        case .es:
            pairs = [
                StormPair(lie: "Nunca vas a salir de esto.", reference: ref("ISA 41:10"),
                          declaration: "Dios está conmigo y me sostiene con la diestra de su justicia."),
                StormPair(lie: "Estás solo en esto.", reference: ref("DEU 31:6"),
                          declaration: "Soy fuerte y valiente, porque el Señor mi Dios va conmigo."),
                StormPair(lie: "Este miedo siempre va a ganar.", reference: ref("2TI 1:7"),
                          declaration: "Tengo espíritu de poder, de amor y de dominio propio."),
                StormPair(lie: "No hay paz para ti.", reference: ref("JHN 14:27"),
                          declaration: "Jesús me da su paz, así que mi corazón no se turba ni tiene miedo."),
            ]
        }
        return StormScript(name: language == .es ? "Miedo" : "Fear", category: .fear, language: language,
                           source: .library, pairs: pairs)
    }
}
