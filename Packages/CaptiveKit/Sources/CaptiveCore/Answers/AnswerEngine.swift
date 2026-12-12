import Foundation

/// Turns a thought into an answer by trying each provider in order inside one
/// overall deadline.
///
/// Rules:
/// - Providers only choose; the engine resolves the choice against the
///   library and rejects any pair id it does not know or whose topic does not
///   match the provider's topic. Verse text always comes from the library.
/// - A tailored declaration is kept only when it is a light edit of the
///   library declaration (see `acceptedTailoring`); otherwise the library text
///   is used unchanged.
/// - A pair shown in the last 14 days is swapped for the best fresh pair in
///   the same topic, unless the topic has no other.
/// - If every provider fails, returns nil or invalid picks, or the deadline
///   passes, the curated keyword pick is used with no tailoring.
public struct AnswerEngine: AnswerProducing {

    public let library: AnswerLibrary
    public let providers: [AnswerProvider]
    public let deadline: TimeInterval

    public init(library: AnswerLibrary, providers: [AnswerProvider], deadline: TimeInterval = 3.0) {
        self.library = library
        self.providers = providers
        self.deadline = deadline
    }

    public func answer(for request: AnswerRequest) async -> Answer {
        let start = Date()
        let engine = self
        let resolved: Resolved? = await Self.withDeadline(deadline) {
            await engine.runChain(request)
        }
        let chosen = resolved ?? fallback(for: request)
        let latencyMs = max(0, Int((Date().timeIntervalSince(start) * 1000).rounded()))
        return Answer(thought: request.thought, pair: chosen.pair, declaration: chosen.declaration,
                      isTailored: chosen.isTailored, source: chosen.source, latencyMs: latencyMs)
    }

    // MARK: - Chain

    struct Resolved: Sendable {
        let pair: AnswerPair
        let declaration: String
        let isTailored: Bool
        let source: AnswerSource
    }

    func runChain(_ request: AnswerRequest) async -> Resolved? {
        for provider in providers {
            if Task.isCancelled { return nil }
            let selection: AnswerSelection?
            do {
                selection = try await provider.select(for: request, from: library)
            } catch {
                continue
            }
            if Task.isCancelled { return nil }
            guard let selection, let resolved = resolve(selection, request: request, source: provider.source) else {
                continue
            }
            return resolved
        }
        return nil
    }

    /// Checks a provider's choice against the library. Nil means "reject and
    /// try the next provider".
    func resolve(_ selection: AnswerSelection, request: AnswerRequest, source: AnswerSource) -> Resolved? {
        guard let chosen = library.pair(id: selection.pairID), chosen.topic == selection.topic else {
            return nil
        }
        if request.excludedPairIDs.contains(chosen.id) {
            let fresh = library.pairs(for: chosen.topic).filter { !request.excludedPairIDs.contains($0.id) }
            if !fresh.isEmpty,
               let swapped = CuratedAnswerProvider.bestPair(among: fresh, thought: request.thought, excluding: []) {
                // The tailoring was written for the other declaration, so drop it.
                return Resolved(pair: swapped, declaration: swapped.declaration, isTailored: false, source: source)
            }
        }
        if let tailored = Self.acceptedTailoring(selection.tailoredDeclaration, of: chosen.declaration) {
            return Resolved(pair: chosen, declaration: tailored, isTailored: true, source: source)
        }
        return Resolved(pair: chosen, declaration: chosen.declaration, isTailored: false, source: source)
    }

    /// The curated pick with no tailoring. Only an empty library reaches the
    /// built-in pair, which is a packaging error, not a content choice.
    func fallback(for request: AnswerRequest) -> Resolved {
        if let pair = CuratedAnswerProvider.pick(for: request, in: library) {
            return Resolved(pair: pair, declaration: pair.declaration, isTailored: false, source: .curated)
        }
        let pair = Self.builtInPair
        return Resolved(pair: pair, declaration: pair.declaration, isTailored: false, source: .curated)
    }

    /// Used only if the bundled library failed to load (TODO(content): ship
    /// with a non-empty `answer_library_v1.json`; this keeps the app from ever
    /// showing a blank Answer screen).
    public static let builtInPair = AnswerPair(
        id: "builtin_take_captive",
        topic: .overthinking,
        verseText: "We demolish arguments and every pretension that sets itself up against the knowledge of God, and we take captive every thought to make it obedient to Christ.",
        verseReference: "2 Corinthians 10:5",
        translation: "NIV",
        declaration: "I take every thought captive to obey Christ.",
        keywords: []
    )

    // MARK: - Tailoring

    /// A tailored declaration may grow by at most this many characters.
    public static let maxTailoringGrowth = 60
    /// ...and must keep at least this share of the original's words.
    public static let minSharedWordRatio = 0.6

    /// The tailored text, or nil when it is missing, unchanged, or more than a
    /// light edit: one phrase may change; the declaration may not be rewritten.
    public static func acceptedTailoring(_ tailored: String?, of original: String) -> String? {
        guard let raw = tailored?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        guard raw != original, !raw.contains("\n") else { return nil }
        guard raw.count <= original.count + maxTailoringGrowth,
              raw.count >= original.count / 2 else { return nil }

        let originalWords = TextMatching.words(ofNormalized: TextMatching.normalize(original))
        let tailoredWords = Set(TextMatching.words(ofNormalized: TextMatching.normalize(raw)))
        guard !originalWords.isEmpty else { return nil }
        let kept = originalWords.filter { tailoredWords.contains($0) }.count
        guard Double(kept) / Double(originalWords.count) >= minSharedWordRatio else { return nil }
        return raw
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
