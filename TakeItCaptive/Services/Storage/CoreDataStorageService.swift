import CoreData
import Foundation
import os
import CaptiveCore

extension Notification.Name {
    /// Posted on the main thread when the thought store changed underneath the
    /// app (for example another context saved, or, once sync is added, an
    /// import from another device).
    /// Screens that show thoughts (Home counter, History) should reload.
    /// The notification carries no user info, and never any thought text.
    static let thoughtsDidChange = Notification.Name("TakeItCaptive.thoughtsDidChange")
}

/// Errors thrown by `CoreDataStorageService`.
enum CoreDataStorageError: Error, Equatable {
    /// The persistent store did not load, so nothing can be read or written.
    case storeUnavailable
    /// No thought with this id exists.
    case notFound(UUID)
}

/// The managed object behind `ThoughtRecord`. Written by hand (the model uses
/// no code generation) so the Swift types are fixed here. Nothing above the
/// storage layer sees this class.
///
/// Model versions: `TakeItCaptive` (v1), `TakeItCaptive 2` (adds rebuke,
/// terrain, language and reference) and `TakeItCaptive 3` (current; adds
/// verdict and returnDates), all optional, migrated lightweight by inference. Add new attributes as a new version, never by
/// editing a shipped one.
///
/// The model (`TakeItCaptive.xcdatamodeld`) follows CloudKit's rules (every
/// attribute optional or defaulted, no unique constraints, no relationships)
/// so iCloud sync can be switched on later without a migration.
@objc(CDThought)
final class CDThought: NSManagedObject {
    @NSManaged var id: UUID?
    @NSManaged var text: String?
    /// `Topic.rawValue` on v1 rows; nil on rows the new engine wrote.
    @NSManaged var topic: String?
    @NSManaged var pairID: String?
    @NSManaged var verseText: String?
    @NSManaged var verseReference: String?
    @NSManaged var translation: String?
    @NSManaged var declaration: String?
    @NSManaged var createdAt: Date?
    @NSManaged var timesSpoken: Int64
    @NSManaged var lastSpokenAt: Date?
    @NSManaged var isOvercome: Bool
    @NSManaged var overcomeAt: Date?
    @NSManaged var isOnboardingCapture: Bool
    // Model version 2 (the Claude answer engine). Optional, so the v1 store
    // migrates lightweight; v1 rows read them as nil.
    /// Name it.
    @NSManaged var rebuke: String?
    /// `Terrain.rawValue`.
    @NSManaged var terrain: String?
    /// `AppLanguage.rawValue`.
    @NSManaged var language: String?
    /// USFM reference, `VerseReference.usfm`.
    @NSManaged var reference: String?
    // Model version 3 (Whose voice is this? and It came back). Optional, so
    // the v2 store migrates lightweight; v2 rows read them as nil.
    /// `VoiceVerdict.rawValue`.
    @NSManaged var verdict: String?
    /// "It came back" dates, JSON-encoded `[Date]` (seconds since 1970).
    /// Binary rather than a relationship keeps the model CloudKit-ready.
    @NSManaged var returnDates: Data?
}

/// Thoughts in a local Core Data store on the device. v1 has no iCloud sync.
/// TODO(sync): to add iCloud later, swap NSPersistentContainer for
/// NSPersistentCloudKitContainer with a private-database container and add
/// the iCloud + Push capabilities; the model is already CloudKit-compatible.
///
/// All work runs on one private-queue background context, so writes are
/// serialized and never touch the main thread.
///
/// Duplicates: a sync (once added) can leave two rows with the same `id`.
/// Reads collapse rows by `id`, and
/// writes update every copy, so the user never sees a duplicate and no copy is
/// deleted (deleting on two devices at once could delete both).
final class CoreDataStorageService: StorageService, @unchecked Sendable {
    // @unchecked Sendable: the container is only touched through `perform` on
    // its contexts, which serializes access.

    static let shared = CoreDataStorageService()

    private static let modelName = "TakeItCaptive"
    private static let entityName = "CDThought"
    private static let transactionAuthor = "app"

    /// Loaded once per process. Building several containers from separate
    /// model instances (tests, previews) makes Core Data unable to match
    /// `CDThought` to a single entity, so every container shares this one.
    private static let managedObjectModel: NSManagedObjectModel = {
        let bundle = Bundle(for: CDThought.self)
        guard let url = bundle.url(forResource: modelName, withExtension: "momd"),
              let model = NSManagedObjectModel(contentsOf: url) else {
            // The model is compiled into the app target from
            // Services/Storage/TakeItCaptive.xcdatamodeld. Missing means a
            // broken build, not a user state.
            fatalError("\(modelName).momd is missing from the app bundle")
        }
        return model
    }()

    let container: NSPersistentContainer
    private let context: NSManagedObjectContext
    private let loadError: Error?
    private let changeCoalescer = MainThreadCoalescer()
    private var remoteChangeObserver: NSObjectProtocol?
    private static let logger = Logger(subsystem: "com.franchiz.takeitcaptive", category: "storage")

    /// - Parameter inMemory: a throwaway store for previews and tests. It is a
    ///   SQLite file in a unique temporary directory rather
    ///   than `/dev/null`: SpeakLife's suite showed that a `/dev/null` store
    ///   can silently lose committed rows once SQLite's page cache spills.
    init(inMemory: Bool = false) {
        let container = NSPersistentContainer(name: CoreDataStorageService.modelName,
                                              managedObjectModel: CoreDataStorageService.managedObjectModel)

        let description: NSPersistentStoreDescription
        if let existing = container.persistentStoreDescriptions.first {
            description = existing
        } else {
            description = NSPersistentStoreDescription()
            container.persistentStoreDescriptions = [description]
        }
        description.shouldMigrateStoreAutomatically = true
        description.shouldInferMappingModelAutomatically = true
        description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
        description.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)

        if inMemory {
            let directory = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
                .appendingPathComponent("TakeItCaptiveScratchStores", isDirectory: true)
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            description.url = directory.appendingPathComponent("\(CoreDataStorageService.modelName).sqlite")
        }

        // SQLite stores load synchronously (shouldAddStoreAsynchronously is
        // false by default), so the error is known when this returns.
        // A box, not a captured `var`: if the SDK marks the completion handler
        // @Sendable, mutating a captured var there is a compile error.
        let loadResult = StoreLoadResult()
        container.loadPersistentStores { _, error in
            if let error { loadResult.error = error }
        }
        let capturedError = loadResult.error
        if let capturedError {
            // Logged, not fatal: the app still opens (onboarding, crisis
            // screen); storage calls throw `storeUnavailable`.
            CoreDataStorageService.logger.error("Persistent store failed to load: \(String(describing: capturedError), privacy: .public)")
        }

        let viewContext = container.viewContext
        viewContext.automaticallyMergesChangesFromParent = true
        viewContext.mergePolicy = NSMergePolicy.mergeByPropertyObjectTrump
        viewContext.undoManager = nil

        let context = container.newBackgroundContext()
        context.automaticallyMergesChangesFromParent = true
        context.mergePolicy = NSMergePolicy.mergeByPropertyObjectTrump
        context.transactionAuthor = CoreDataStorageService.transactionAuthor
        context.undoManager = nil

        self.container = container
        self.context = context
        self.loadError = capturedError

        observeRemoteChanges()
    }

    deinit {
        if let remoteChangeObserver {
            NotificationCenter.default.removeObserver(remoteChangeObserver)
        }
    }

    // MARK: - StorageService

    func allThoughts() async throws -> [ThoughtRecord] {
        try checkLoaded()
        return try await context.perform {
            let request = NSFetchRequest<CDThought>(entityName: Self.entityName)
            request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: false)]
            let objects = try self.context.fetch(request)
            return Self.collapseDuplicates(objects)
        }
    }

    func thought(id: UUID) async throws -> ThoughtRecord? {
        try checkLoaded()
        return try await context.perform {
            let copies = try self.fetchCopies(of: id)
            return Self.collapseDuplicates(copies).first
        }
    }

    func insert(_ record: ThoughtRecord) async throws {
        try checkLoaded()
        try await context.perform {
            // Upsert: a second insert of the same id updates the row instead
            // of creating a duplicate.
            let copies = try self.fetchCopies(of: record.id)
            if copies.isEmpty {
                let entity = Self.managedObjectModel.entitiesByName[Self.entityName]!
                let object = CDThought(entity: entity, insertInto: self.context)
                Self.apply(record, to: object)
            } else {
                for object in copies {
                    Self.apply(record, to: object)
                }
            }
            try self.saveContext()
        }
    }

    @discardableResult
    func recordSpoken(thoughtID: UUID, at date: Date) async throws -> ThoughtRecord {
        try checkLoaded()
        return try await context.perform {
            let copies = try self.fetchCopies(of: thoughtID)
            guard var record = Self.collapseDuplicates(copies).first else {
                throw CoreDataStorageError.notFound(thoughtID)
            }
            record.timesSpoken += 1
            record.lastSpokenAt = date
            for object in copies {
                Self.apply(record, to: object)
            }
            try self.saveContext()
            return record
        }
    }

    @discardableResult
    func recordReturn(thoughtID: UUID, at date: Date) async throws -> ThoughtRecord {
        try checkLoaded()
        return try await context.perform {
            let copies = try self.fetchCopies(of: thoughtID)
            guard var record = Self.collapseDuplicates(copies).first else {
                throw CoreDataStorageError.notFound(thoughtID)
            }
            record.returnDates = (record.returnDates + [date]).sorted()
            for object in copies {
                Self.apply(record, to: object)
            }
            try self.saveContext()
            return record
        }
    }

    func setOvercome(thoughtID: UUID, _ overcome: Bool, at date: Date) async throws {
        try checkLoaded()
        try await context.perform {
            let copies = try self.fetchCopies(of: thoughtID)
            guard var record = Self.collapseDuplicates(copies).first else {
                throw CoreDataStorageError.notFound(thoughtID)
            }
            record.isOvercome = overcome
            record.overcomeAt = overcome ? date : nil
            for object in copies {
                Self.apply(record, to: object)
            }
            try self.saveContext()
        }
    }

    // MARK: - Helpers

    private func checkLoaded() throws {
        if loadError != nil {
            throw CoreDataStorageError.storeUnavailable
        }
    }

    private func fetchCopies(of id: UUID) throws -> [CDThought] {
        let request = NSFetchRequest<CDThought>(entityName: Self.entityName)
        request.predicate = NSPredicate(format: "id == %@", id as NSUUID)
        return try context.fetch(request)
    }

    private func saveContext() throws {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            context.rollback()
            Self.logger.error("Save failed: \(String(describing: (error as NSError).code), privacy: .public)")
            throw error
        }
    }

    // MARK: - Mapping

    private static func apply(_ record: ThoughtRecord, to object: CDThought) {
        object.id = record.id
        object.text = record.text
        object.topic = record.topic?.rawValue
        object.pairID = record.pairID
        object.verseText = record.verseText
        object.verseReference = record.verseReference
        object.translation = record.translation
        object.declaration = record.declaration
        object.createdAt = record.createdAt
        object.timesSpoken = Int64(record.timesSpoken)
        object.lastSpokenAt = record.lastSpokenAt
        object.isOvercome = record.isOvercome
        object.overcomeAt = record.overcomeAt
        object.isOnboardingCapture = record.isOnboardingCapture
        object.rebuke = record.rebuke
        object.terrain = record.terrain?.rawValue
        object.language = record.language?.rawValue
        object.reference = record.reference?.usfm
        object.verdict = record.verdict?.rawValue
        object.returnDates = Self.encodeDates(record.returnDates)
    }

    // "It came back" dates as plain seconds since 1970, so the stored form
    // never depends on a date strategy.
    static func encodeDates(_ dates: [Date]) -> Data? {
        guard !dates.isEmpty else { return nil }
        return try? JSONEncoder().encode(dates.map(\.timeIntervalSince1970))
    }

    static func decodeDates(_ data: Data?) -> [Date] {
        guard let data, let seconds = try? JSONDecoder().decode([Double].self, from: data) else { return [] }
        return seconds.map(Date.init(timeIntervalSince1970:))
    }

    /// Nil for a row with no id (only possible from a damaged sync).
    private static func record(from object: CDThought) -> ThoughtRecord? {
        guard let id = object.id else { return nil }
        return ThoughtRecord(
            id: id,
            text: object.text ?? "",
            // Values this version does not know (written by a newer version)
            // read as nil rather than hiding the thought.
            topic: object.topic.flatMap { Topic(rawValue: $0) },
            terrain: object.terrain.flatMap { Terrain(rawValue: $0) },
            language: object.language.flatMap { AppLanguage(rawValue: $0) },
            rebuke: object.rebuke ?? "",
            reference: object.reference.flatMap { VerseReference($0) },
            pairID: object.pairID ?? "",
            verseText: object.verseText ?? "",
            verseReference: object.verseReference ?? "",
            translation: object.translation ?? "",
            declaration: object.declaration ?? "",
            createdAt: object.createdAt ?? Date(timeIntervalSince1970: 0),
            timesSpoken: Int(max(object.timesSpoken, 0)),
            lastSpokenAt: object.lastSpokenAt,
            isOvercome: object.isOvercome,
            overcomeAt: object.overcomeAt,
            isOnboardingCapture: object.isOnboardingCapture,
            verdict: object.verdict.flatMap { VoiceVerdict(rawValue: $0) },
            returnDates: decodeDates(object.returnDates)
        )
    }

    /// One record per id, newest first. When CloudKit left several copies of a
    /// thought, the copy spoken most wins (then the most recently spoken), so
    /// the counter never goes backwards.
    static func collapseDuplicates(_ objects: [CDThought]) -> [ThoughtRecord] {
        var best: [UUID: ThoughtRecord] = [:]
        for object in objects {
            guard let candidate = record(from: object) else { continue }
            if let current = best[candidate.id] {
                // Returns marked on either copy all count.
                let returns = Array(Set(current.returnDates + candidate.returnDates)).sorted()
                var winner = isPreferred(candidate, over: current) ? candidate : current
                winner.returnDates = returns
                if winner.verdict == nil { winner.verdict = current.verdict ?? candidate.verdict }
                best[candidate.id] = winner
            } else {
                best[candidate.id] = candidate
            }
        }
        return best.values.sorted { lhs, rhs in
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    private static func isPreferred(_ candidate: ThoughtRecord, over current: ThoughtRecord) -> Bool {
        if candidate.timesSpoken != current.timesSpoken {
            return candidate.timesSpoken > current.timesSpoken
        }
        let candidateSpoken = candidate.lastSpokenAt ?? .distantPast
        let currentSpoken = current.lastSpokenAt ?? .distantPast
        if candidateSpoken != currentSpoken {
            return candidateSpoken > currentSpoken
        }
        // Prefer an Overcome mark so a thought the user finished stays finished.
        return candidate.isOvercome && !current.isOvercome
    }

    // MARK: - Remote changes

    private func observeRemoteChanges() {
        let coalescer = changeCoalescer
        remoteChangeObserver = NotificationCenter.default.addObserver(
            forName: .NSPersistentStoreRemoteChange,
            object: container.persistentStoreCoordinator,
            queue: nil
        ) { _ in
            // Several notifications can arrive per change; screens need one.
            coalescer.schedule {
                NotificationCenter.default.post(name: .thoughtsDidChange, object: nil)
            }
        }
    }
}

/// Carries the store-loading error out of the (synchronous) completion handler.
private final class StoreLoadResult: @unchecked Sendable {
    var error: Error?
}

/// Collapses bursts of calls into one, run on the main thread after a short
/// quiet period.
private final class MainThreadCoalescer: @unchecked Sendable {
    // @unchecked Sendable: `pending` is only read and written on the main queue.
    private var pending: DispatchWorkItem?
    private let delay: TimeInterval

    init(delay: TimeInterval = 0.5) {
        self.delay = delay
    }

    func schedule(_ work: @escaping @Sendable () -> Void) {
        DispatchQueue.main.async {
            self.pending?.cancel()
            let item = DispatchWorkItem(block: work)
            self.pending = item
            DispatchQueue.main.asyncAfter(deadline: .now() + self.delay, execute: item)
        }
    }
}
