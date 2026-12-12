import CloudKit
import CoreData
import Foundation
import os
import CaptiveCore

extension Notification.Name {
    /// Posted on the main thread when the thought store changed underneath the
    /// app, most often because CloudKit imported changes from another device.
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
/// CloudKit rules for the model (`TakeItCaptive.xcdatamodeld`): every attribute
/// is optional or has a default, no unique constraints, no relationships.
/// Never rename or retype an attribute once the schema is deployed to the
/// CloudKit production environment; add a new attribute instead.
@objc(CDThought)
final class CDThought: NSManagedObject {
    @NSManaged var id: UUID?
    @NSManaged var text: String?
    /// `Topic.rawValue`.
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
}

/// Thoughts in Core Data, mirrored to the user's private CloudKit database so
/// history and the counter follow them to a new phone with no login. Works
/// offline; CloudKit syncs when it can.
///
/// All work runs on one private-queue background context, so writes are
/// serialized and never touch the main thread.
///
/// Duplicates: CloudKit can leave two rows with the same `id` after a sync
/// (for example after a reset or a restore). Reads collapse rows by `id`, and
/// writes update every copy, so the user never sees a duplicate and no copy is
/// deleted (deleting on two devices at once could delete both).
final class CoreDataStorageService: StorageService, @unchecked Sendable {
    // @unchecked Sendable: the container is only touched through `perform` on
    // its contexts, which serializes access.

    static let shared = CoreDataStorageService()

    static let cloudKitContainerIdentifier = "iCloud.com.franchiz.takeitcaptive"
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

    /// XCTest host runs must never mirror test rows into a real iCloud account.
    private static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || NSClassFromString("XCTestCase") != nil
    }

    let container: NSPersistentCloudKitContainer
    private let context: NSManagedObjectContext
    private let loadError: Error?
    private let changeCoalescer = MainThreadCoalescer()
    private var remoteChangeObserver: NSObjectProtocol?
    private static let logger = Logger(subsystem: "com.franchiz.takeitcaptive", category: "storage")

    /// - Parameter inMemory: a throwaway store for previews and tests, with no
    ///   CloudKit. It is a SQLite file in a unique temporary directory rather
    ///   than `/dev/null`: SpeakLife's suite showed that a `/dev/null` store
    ///   can silently lose committed rows once SQLite's page cache spills.
    init(inMemory: Bool = false) {
        let container = NSPersistentCloudKitContainer(name: CoreDataStorageService.modelName,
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
            // Must be cleared, not just left unset: the container fills it in
            // from the iCloud entitlement on its own.
            description.cloudKitContainerOptions = nil
        } else if CoreDataStorageService.isRunningTests {
            description.cloudKitContainerOptions = nil
        } else {
            let options = NSPersistentCloudKitContainerOptions(containerIdentifier: CoreDataStorageService.cloudKitContainerIdentifier)
            options.databaseScope = .private
            description.cloudKitContainerOptions = options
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
        initializeCloudKitSchemaIfRequested(inMemory: inMemory)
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
        object.topic = record.topic.rawValue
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
    }

    /// Nil for a row with no id (only possible from a damaged sync).
    private static func record(from object: CDThought) -> ThoughtRecord? {
        guard let id = object.id else { return nil }
        return ThoughtRecord(
            id: id,
            text: object.text ?? "",
            // A topic this version does not know (written by a newer version
            // on another device) falls back to anxiety rather than hiding the
            // thought.
            topic: Topic(rawValue: object.topic ?? "") ?? .anxiety,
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
            isOnboardingCapture: object.isOnboardingCapture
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
                if isPreferred(candidate, over: current) {
                    best[candidate.id] = candidate
                }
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
            // Several notifications arrive per CloudKit import; screens need one.
            coalescer.schedule {
                NotificationCenter.default.post(name: .thoughtsDidChange, object: nil)
            }
        }
    }

    /// Pushes the schema to the CloudKit development environment. Slow and
    /// needs a signed-in iCloud account, so it runs only when the app is
    /// launched with the `-initializeCloudKitSchema` argument (add it in the
    /// scheme's Run arguments once, run on a device, then remove it).
    /// TODO(cloudkit): after that run, deploy the schema to Production in the
    /// CloudKit Console before the first App Store build.
    private func initializeCloudKitSchemaIfRequested(inMemory: Bool) {
        #if DEBUG
        guard !inMemory, !Self.isRunningTests,
              ProcessInfo.processInfo.arguments.contains("-initializeCloudKitSchema") else { return }
        do {
            try container.initializeCloudKitSchema(options: [])
            Self.logger.info("CloudKit schema initialized")
        } catch {
            Self.logger.error("CloudKit schema init failed: \(String(describing: error), privacy: .public)")
        }
        #endif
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
