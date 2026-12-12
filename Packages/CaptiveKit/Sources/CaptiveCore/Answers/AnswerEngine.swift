import Foundation

/// Turns a thought into an answer: Claude through the proxy first, then the
/// reviewed library, inside one overall deadline.
///
/// Rules, in order:
/// - A decline stays a decline. When a provider declines (Claude will not
///   write for a request to harm someone), the engine returns `.declined` and
///   no fallback answer is written.
/// - House rules. A written rebuke that fails `HouseRules.followsRebukeRules`
///   is replaced by the reviewed rebuke for its terrain. A written declaration
///   that fails `HouseRules.followsHouseRules` is replaced by the reviewed
///   pair for its terrain: its declaration and the verse it stands on, so a
///   declaration never ends up under someone else's verse. Library lines were
///   reviewed by a person and are not re-checked.
/// - Verse text comes from the bundled Bible (`VerseLookup`), never from a
///   model. A reference that is missing, malformed or not in the bundled Bible
///   falls back to the library pair, the same way.
/// - Offline, timeout, a bad response or a passed deadline: the library pick.
/// - Only an empty library (a packaging error) reaches the built-in pair.
public struct AnswerEngine: AnswerProducing {

    public let library: AnswerLibrary
    public let providers: [AnswerProvider]
    public let verses: VerseLookup
    public let deadline: TimeInterval

    /// Claude's own request times out at 8 seconds; the engine allows a
    /// little more so that timeout, not this one, usually ends the wait.
    public static let defaultDeadline: TimeInterval = 8.5

    public init(library: AnswerLibrary, providers: [AnswerProvider], verses: VerseLookup,
                deadline: TimeInterval = AnswerEngine.defaultDeadline) {
        self.library = library
        self.providers = providers
        self.verses = verses
        self.deadline = deadline
    }

    public func answer(for request: AnswerRequest) async -> AnswerOutcome {
        let start = Date()
        let engine = self
        let chained: Chained? = await Self.withDeadline(deadline) {
            await engine.runChain(request)
        }
        let resolved: Resolved
        switch chained {
        case .declined(let message)?:
            return .declined(message: message)
        case .written(let written, let source)?:
            resolved = resolve(written, source: source, request: request)
        case nil:
            resolved = libraryFallback(for: request)
        }
        let latencyMs = max(0, Int((Date().timeIntervalSince(start) * 1000).rounded()))
        return .answered(Answer(
            thought: request.thought,
            terrain: resolved.terrain,
            language: resolved.language,
            rebuke: resolved.rebuke,
            declaration: resolved.declaration,
            reference: resolved.reference,
            verseText: resolved.verseText,
            referenceDisplay: verses.displayReference(resolved.reference, language: resolved.language),
            translation: verses.translationCode(for: resolved.language),
            source: resolved.source,
            latencyMs: latencyMs,
            pairID: resolved.pairID,
            usedReviewedLines: resolved.usedReviewedLines
        ))
    }

    // MARK: - Chain

    enum Chained: Sendable {
        case written(WrittenAnswer, AnswerSource)
        case declined(String)
    }

    struct Resolved: Sendable {
        let terrain: Terrain
        let language: AppLanguage
        let rebuke: String
        let declaration: String
        let reference: VerseReference
        let verseText: String
        let source: AnswerSource
        let pairID: String?
        let usedReviewedLines: Bool
    }

    /// Each provider in order. A throw or nil moves on; a decline ends the
    /// chain; the first usable written answer wins.
    func runChain(_ request: AnswerRequest) async -> Chained? {
        for provider in providers {
            if Task.isCancelled { return nil }
            let reply: ProviderReply?
            do {
                reply = try await provider.write(for: request)
            } catch {
                continue
            }
            if Task.isCancelled { return nil }
            switch reply {
            case .declined(let message)?:
                return .declined(message)
            case .written(let written)?:
                let rebuke = written.rebuke.trimmingCharacters(in: .whitespacesAndNewlines)
                let declaration = written.declaration.trimmingCharacters(in: .whitespacesAndNewlines)
                // Two empty lines are not an answer; one empty line is
                // repaired in `resolve`.
                guard !(rebuke.isEmpty && declaration.isEmpty) else { continue }
                return .written(written, provider.source)
            case nil:
                continue
            }
        }
        return nil
    }

    // MARK: - Resolve

    /// Checks a written answer and repairs it from the library where it
    /// breaks a rule. Never fails.
    func resolve(_ written: WrittenAnswer, source: AnswerSource, request: AnswerRequest) -> Resolved {
        let language = written.language
        let terrain = written.terrain
        let isReviewed = written.pairID != nil
        let scoped = AnswerRequest(thought: request.thought, language: language,
                                   preferredTerrains: request.preferredTerrains,
                                   excludedPairIDs: request.excludedPairIDs)
        // Reviewed pairs in this terrain and language, best first. Only read
        // when something needs replacing.
        var reviewedCache: [LibraryMatcher.Pick]?
        func reviewed() -> [LibraryMatcher.Pick] {
            if let reviewedCache { return reviewedCache }
            let picks = LibraryMatcher.ranked(in: terrain, for: scoped, in: library)
                .filter { $0.language == language }
            reviewedCache = picks
            return picks
        }

        var usedReviewed = false
        var pairID = written.pairID

        // Name it.
        var rebuke = written.rebuke.trimmingCharacters(in: .whitespacesAndNewlines)
        if !isReviewed && !HouseRules.followsRebukeRules(rebuke, language: language) {
            rebuke = reviewed().first?.lines.rebuke ?? terrain.builtInRebuke(language)
            usedReviewed = true
        } else if rebuke.isEmpty {
            rebuke = terrain.builtInRebuke(language)
            usedReviewed = true
        }

        // Beat it, and the verse it stands on.
        var declaration = written.declaration.trimmingCharacters(in: .whitespacesAndNewlines)
        var reference = written.reference
        var verseText = reference.flatMap { verses.verseText(for: $0, language: language) }
        let declarationOK = isReviewed
            ? !declaration.isEmpty
            : HouseRules.followsHouseRules(declaration, rebuke: rebuke, language: language)

        if !declarationOK || verseText == nil || reference == nil {
            usedReviewed = true
            let others = reviewed().filter { $0.pair.id != written.pairID }
            if let found = firstFound(in: others, language: language) {
                declaration = found.pick.lines.declaration
                reference = found.pick.pair.reference
                verseText = found.text
                pairID = found.pick.pair.id
            } else {
                declaration = Self.builtInDeclaration(language)
                reference = Self.builtInReference
                verseText = builtInVerseText(language)
                pairID = nil
            }
        }

        return Resolved(terrain: terrain, language: language, rebuke: rebuke, declaration: declaration,
                        reference: reference ?? Self.builtInReference,
                        verseText: verseText ?? builtInVerseText(language),
                        source: source, pairID: pairID, usedReviewedLines: usedReviewed)
    }

    /// The first pick whose verse is in the bundled Bible.
    func firstFound(in picks: [LibraryMatcher.Pick], language: AppLanguage) -> (pick: LibraryMatcher.Pick, text: String)? {
        for pick in picks {
            if let text = verses.verseText(for: pick.pair.reference, language: language) {
                return (pick: pick, text: text)
            }
        }
        return nil
    }

    /// What the user gets when Claude cannot answer: the library pick, or
    /// with an empty library the built-in pair in the classified terrain.
    func libraryFallback(for request: AnswerRequest) -> Resolved {
        if let pick = LibraryMatcher.pick(for: request, in: library) {
            let written = WrittenAnswer(terrain: pick.pair.terrain, rebuke: pick.lines.rebuke,
                                        declaration: pick.lines.declaration, reference: pick.pair.reference,
                                        language: pick.language, pairID: pick.pair.id)
            return resolve(written, source: .library, request: request)
        }
        let terrain = TerrainClassifier(library: library)
            .terrain(for: request.thought, preferred: request.preferredTerrains)
        let language = request.language
        return Resolved(terrain: terrain, language: language, rebuke: terrain.builtInRebuke(language),
                        declaration: Self.builtInDeclaration(language), reference: Self.builtInReference,
                        verseText: builtInVerseText(language), source: .library, pairID: nil,
                        usedReviewedLines: true)
    }

    // MARK: - Built-in pair

    /// Used only when the library has nothing to offer (TODO(content): ship a
    /// non-empty `answer_library_v2.json`). 2 Corinthians 5:17, SpeakLife's
    /// own last-resort line, so even the degenerate path speaks a reviewed
    /// declaration. TODO(content-es): native review of the Spanish line.
    public static let builtInReference = VerseReference(book: "2CO", chapter: 5, verse: 17)!

    public static func builtInDeclaration(_ language: AppLanguage) -> String {
        switch language {
        case .en: return "I am a new creation in Christ. The old is gone for good."
        case .es: return "Soy una nueva creación en Cristo, y lo viejo ya pasó para siempre."
        }
    }

    /// The bundled Bible's text when it can be read; otherwise the same verse
    /// copied from it (BSB / RV1909), so the screen is never blank.
    func builtInVerseText(_ language: AppLanguage) -> String {
        if let text = verses.verseText(for: Self.builtInReference, language: language) { return text }
        switch language {
        case .en:
            return "Therefore if anyone is in Christ, he is a new creation. The old has passed away. Behold, the new has come!"
        case .es:
            return "De modo que si alguno está en Cristo, nueva criatura es: las cosas viejas pasaron; he aquí todas son hechas nuevas."
        }
    }

    // MARK: - Deadline

    /// Runs `operation` and returns its value, or nil once `seconds` pass,
    /// whichever comes first. Returns at the deadline even if the operation
    /// ignores cancellation; the operation is cancelled either way.
    static func withDeadline<T: Sendable>(_ seconds: TimeInterval,
                                          operation: @escaping @Sendable () async -> T?) async -> T? {
        let nanos = UInt64(max(0, seconds) * 1_000_000_000)
        return await withCheckedContinuation { (continuation: CheckedContinuation<T?, Never>) in
            let race = DeadlineRace<T>(continuation)
            let work = Task {
                let value = await operation()
                race.finish(value)
            }
            let timer = Task {
                try? await Task.sleep(nanoseconds: nanos)
                race.finish(nil)
            }
            race.attach(work: work, timer: timer)
        }
    }
}

/// Resumes the continuation exactly once and cancels whichever side lost.
private final class DeadlineRace<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<T?, Never>?
    private var work: Task<Void, Never>?
    private var timer: Task<Void, Never>?
    private var finished = false

    init(_ continuation: CheckedContinuation<T?, Never>) {
        self.continuation = continuation
    }

    func attach(work: Task<Void, Never>, timer: Task<Void, Never>) {
        lock.lock()
        let alreadyFinished = finished
        if !alreadyFinished {
            self.work = work
            self.timer = timer
        }
        lock.unlock()
        if alreadyFinished {
            work.cancel()
            timer.cancel()
        }
    }

    func finish(_ value: T?) {
        lock.lock()
        guard !finished else {
            lock.unlock()
            return
        }
        finished = true
        let continuation = self.continuation
        let work = self.work
        let timer = self.timer
        self.continuation = nil
        self.work = nil
        self.timer = nil
        lock.unlock()

        continuation?.resume(returning: value)
        work?.cancel()
        timer?.cancel()
    }
}
