import Foundation

// MARK: - Quick Catch

/// Where a thought was caught (analytics `thought_caught` `entry`). Raw
/// values are stored and sent to analytics, so never rename one.
public enum CatchEntry: String, Codable, CaseIterable, Sendable, Hashable {
    /// The Quick Catch screen opened inside the app.
    case app
    /// The Quick Catch Home Screen or Lock Screen widget.
    case widget
    /// The Control Center (or Lock Screen) control, iOS 18 and up.
    case control
    /// The "Catch a thought" App Shortcut: Siri, the Shortcuts app or the
    /// Action button. iOS doesn't tell the app which of the three ran it.
    case shortcut
    /// A check-in question answered yes on Home ("Is your body talking to you?").
    case checkin
}

/// A thought caught in a few seconds, waiting to be answered. Kept on the
/// device only (the App Group's defaults, so the App Shortcut can write it
/// without opening the app). Never sent anywhere until the user answers it.
public struct CaughtThought: Codable, Equatable, Identifiable, Sendable, Hashable {
    public let id: UUID
    public let text: String
    public let caughtAt: Date
    public let entry: CatchEntry
    /// False until `thought_caught` was sent. The App Shortcut runs without
    /// analytics; the app reports its catches the next time it opens.
    public var reported: Bool

    public init(id: UUID = UUID(), text: String, caughtAt: Date, entry: CatchEntry, reported: Bool = false) {
        self.id = id
        self.text = text
        self.caughtAt = caughtAt
        self.entry = entry
        self.reported = reported
    }
}

/// The Inbox of caught thoughts. Catching is free and never counts against
/// the free allowance; answering one goes through the usual capture, which
/// does.
public struct QuickCatchInbox: Codable, Equatable, Sendable {
    /// Longest thought kept; the proxy takes the same.
    public static let maxTextLength = 1000
    /// Oldest catches drop off past this many.
    public static let capacity = 50

    /// Oldest first.
    public private(set) var items: [CaughtThought]

    public init(items: [CaughtThought] = []) {
        self.items = items.sorted { $0.caughtAt < $1.caughtAt }
    }

    /// Newest first, for the Inbox list.
    public var pending: [CaughtThought] { items.reversed() }

    public var count: Int { items.count }
    public var isEmpty: Bool { items.isEmpty }

    /// Adds a catch. Returns nil for an empty thought.
    @discardableResult
    public mutating func add(_ text: String, entry: CatchEntry, at date: Date,
                             reported: Bool = false) -> CaughtThought? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let item = CaughtThought(text: String(trimmed.prefix(Self.maxTextLength)), caughtAt: date,
                                 entry: entry, reported: reported)
        items.append(item)
        if items.count > Self.capacity {
            items.removeFirst(items.count - Self.capacity)
        }
        return item
    }

    public mutating func remove(id: UUID) {
        items.removeAll { $0.id == id }
    }

    /// Caught on the same calendar day as `now`, newest first (the evening
    /// check-in's "caught today").
    public func caughtToday(now: Date = Date(), calendar: Calendar = .current) -> [CaughtThought] {
        pending.filter { calendar.isDate($0.caughtAt, inSameDayAs: now) }
    }

    /// Catches not yet reported to analytics; marks them reported.
    public mutating func takeUnreported() -> [CaughtThought] {
        var taken: [CaughtThought] = []
        for index in items.indices where !items[index].reported {
            items[index].reported = true
            taken.append(items[index])
        }
        return taken
    }
}

/// What catching a thought did.
public enum CatchResult: Equatable, Sendable {
    case caught(CaughtThought)
    /// Crisis signs: nothing is stored. Show the crisis screen (or, outside
    /// the app, the crisis line).
    case crisis
    /// Nothing to catch.
    case empty
}

/// Every catch, from any entry, goes through the on-device crisis check
/// first, before anything is stored.
public enum QuickCatcher {
    public static func catchThought(_ text: String, entry: CatchEntry, safety: SafetyChecking,
                                    inbox: inout QuickCatchInbox, now: Date = Date(),
                                    reported: Bool = false) -> CatchResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }
        if safety.assess(trimmed) == .crisis { return .crisis }
        guard let item = inbox.add(trimmed, entry: entry, at: now, reported: reported) else { return .empty }
        return .caught(item)
    }
}

/// `takeitcaptive://catch?from=widget`: opens the Quick Catch screen. The
/// widget extension and the control use these URLs too.
public enum QuickCatchLink {
    public static let host = "catch"
    public static let widgetURL = URL(string: "takeitcaptive://catch?from=widget")!
    public static let controlURL = URL(string: "takeitcaptive://catch?from=control")!

    /// The entry a catch link names, or nil when the URL is not one.
    public static func entry(for url: URL) -> CatchEntry? {
        guard url.scheme?.lowercased() == "takeitcaptive", url.host?.lowercased() == host else { return nil }
        let from = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "from" }?.value?.lowercased()
        switch from {
        case CatchEntry.widget.rawValue: return .widget
        case CatchEntry.control.rawValue: return .control
        default: return .app
        }
    }
}
