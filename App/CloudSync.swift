import CloudKit
import Foundation
import os

/// A counter as it comes back from CloudKit, free of any CloudKit type.
struct RemoteCounter {
    var id: UUID
    var title: String
    var date: Date
    var mode: CounterMode
    var countTodayAsDayOne: Bool
    var milestoneEvery: Int?
    var createdAt: Date
}

struct RemoteNote {
    var id: UUID
    var text: String
    var done: Bool
    var order: Double
}

enum CloudError: Error {
    case noAccount
    case failed
    case limitReached
}

/// What survives a relaunch: the engines' own state and the server's version stamp of each record.
private struct CloudState: Codable {
    var privateEngine: CKSyncEngine.State.Serialization?
    var sharedEngine: CKSyncEngine.State.Serialization?
    /// The encoded system fields of each record, keyed "<zone>/<record>". A save without them is a new record.
    var systemFields: [String: Data] = [:]
    /// Counter id to the iCloud name of whoever owns its zone, a guest needs it to address that zone.
    var guestOwners: [String: String] = [:]
}

/// Shares counters through CloudKit. Only a counter whose role is not `.local` ever reaches this class,
/// and nothing here runs until one exists, so a user who never shares makes no CloudKit call.
@MainActor
final class CloudSync: CKSyncEngineDelegate {
    static let containerID = "iCloud.com.clementpz.days"
    static let guestLimit = 5
    static let appStoreURL = URL(string: "https://apps.apple.com/app/id6816046229")!
    private nonisolated static let zonePrefix = "counter-"
    private nonisolated static let counterType = "Counter"
    private nonisolated static let noteType = "Note"

    private let log = Logger(subsystem: "com.clementpz.days", category: "cloud")
    private unowned let store: CounterStore
    private var state: CloudState
    private var privateEngine: CKSyncEngine?
    private var sharedEngine: CKSyncEngine?
    /// Lines that arrived before their counter did.
    private var orphanNotes: [UUID: [RemoteNote]] = [:]

    private(set) lazy var container = CKContainer(identifier: Self.containerID)

    init(store: CounterStore) {
        self.store = store
        state = Self.loadState()
    }

    // MARK: Lifecycle

    /// Starts both engines, safe to call again.
    func start() {
        guard privateEngine == nil else { return }
        privateEngine = CKSyncEngine(.init(
            database: container.privateCloudDatabase, stateSerialization: state.privateEngine, delegate: self))
        sharedEngine = CKSyncEngine(.init(
            database: container.sharedCloudDatabase, stateSerialization: state.sharedEngine, delegate: self))
    }

    /// Pulls what changed, called when the app comes to the foreground.
    func refresh() async {
        guard privateEngine != nil else { return }
        do {
            try await privateEngine?.fetchChanges()
            try await sharedEngine?.fetchChanges()
        } catch {
            log.error("Refresh failed: \(error.localizedDescription)")
        }
    }

    /// Joins a counter someone shared, from the link they sent.
    func accept(_ metadata: CKShare.Metadata) async {
        start()
        do {
            _ = try await container.accept(metadata)
            try await sharedEngine?.fetchChanges()
        } catch {
            log.error("Accepting a share failed: \(error.localizedDescription)")
            store.notice = String(localized: "Could not open this shared counter. Try the link again.")
        }
    }

    // MARK: Owner side

    /// Puts a counter in iCloud and returns its share, ready for the sharing sheet.
    func prepareShare(for id: UUID) async throws -> CKShare {
        guard try await container.accountStatus() == .available else { throw CloudError.noAccount }
        start()
        guard let privateEngine, let counter = store.beginSharing(id: id) else { throw CloudError.failed }
        let zoneID = ownerZoneID(id)
        var shareFound = false
        do {
            privateEngine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: zoneID))])
            var changes: [CKSyncEngine.PendingRecordZoneChange] = [.saveRecord(recordID(zoneID, id.uuidString))]
            for line in counter.notes where !line.text.isEmpty {
                changes.append(.saveRecord(recordID(zoneID, line.id.uuidString)))
            }
            privateEngine.state.add(pendingRecordZoneChanges: changes)
            try await privateEngine.sendChanges()

            let database = container.privateCloudDatabase
            let shareID = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zoneID)
            var share: CKShare
            if let existing = try? await database.record(for: shareID) as? CKShare {
                share = existing
            } else {
                let new = CKShare(recordZoneID: zoneID)
                new[CKShare.SystemFieldKey.title] = counter.title
                new.publicPermission = .readWrite
                let results = try await database.modifyRecords(saving: [new], deleting: [])
                guard let saved = try results.saveResults[new.recordID]?.get() as? CKShare else { throw CloudError.failed }
                share = saved
            }
            shareFound = true
            remember(share)
            applyOwnerShare(share, counterID: id)
            let guests = share.participants.filter { $0.role != .owner && $0.acceptanceStatus != .removed }.count
            if guests >= Self.guestLimit { throw CloudError.limitReached }
            // The link was switched off at the limit, a guest has left since: open it again.
            if share.publicPermission == .none {
                share.publicPermission = .readWrite
                let results = try await database.modifyRecords(saving: [share], deleting: [])
                guard let saved = try results.saveResults[share.recordID]?.get() as? CKShare else { throw CloudError.failed }
                share = saved
                remember(share)
            }
            return share
        } catch {
            if !shareFound { stopSharing(id: id) }
            throw error
        }
    }

    /// Back to a private counter: the zone goes, and with it every guest's copy.
    func stopSharing(id: UUID) {
        guard let privateEngine else { return }
        let zoneID = ownerZoneID(id)
        dropPending(in: zoneID, engine: privateEngine)
        privateEngine.state.add(pendingDatabaseChanges: [.deleteZone(zoneID)])
        forgetFields(in: zoneID)
        store.endSharing(id: id)
    }

    // MARK: Local changes

    func counterChanged(_ counter: Counter) {
        guard counter.role == .owner, let engine = engine(for: .owner) else { return }
        engine.state.add(pendingRecordZoneChanges: [.saveRecord(recordID(ownerZoneID(counter.id), counter.id.uuidString))])
    }

    func noteChanged(counterID: UUID, role: ShareRole, note: NoteLine) {
        guard let engine = engine(for: role), let zoneID = zoneID(counterID, role) else { return }
        let id = recordID(zoneID, note.id.uuidString)
        // A line nobody typed in stays on this phone, otherwise every guest would add its own empty one.
        guard !note.text.isEmpty || state.systemFields[key(id)] != nil else { return }
        engine.state.add(pendingRecordZoneChanges: [.saveRecord(id)])
    }

    func noteDeleted(counterID: UUID, role: ShareRole, noteID: UUID) {
        guard let engine = engine(for: role), let zoneID = zoneID(counterID, role) else { return }
        let id = recordID(zoneID, noteID.uuidString)
        engine.state.remove(pendingRecordZoneChanges: [.saveRecord(id)])
        guard state.systemFields[key(id)] != nil else { return }
        engine.state.add(pendingRecordZoneChanges: [.deleteRecord(id)])
    }

    /// The owner deleting removes the zone for everyone, a guest deleting is leaving.
    func counterDeleted(_ counter: Counter) {
        switch counter.role {
        case .local:
            return
        case .owner:
            guard let engine = engine(for: .owner) else { return }
            let zoneID = ownerZoneID(counter.id)
            dropPending(in: zoneID, engine: engine)
            engine.state.add(pendingDatabaseChanges: [.deleteZone(zoneID)])
            forgetFields(in: zoneID)
        case .guest:
            guard let engine = engine(for: .guest), let zoneID = zoneID(counter.id, .guest) else { return }
            dropPending(in: zoneID, engine: engine)
            engine.state.add(pendingRecordZoneChanges: [
                .deleteRecord(CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zoneID))
            ])
            forgetFields(in: zoneID)
            state.guestOwners[counter.id.uuidString] = nil
            saveState()
        }
    }

    // MARK: Delegate

    nonisolated func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        await handle(event, syncEngine)
    }

    nonisolated func nextRecordZoneChangeBatch(
        _ context: CKSyncEngine.SendChangesContext, syncEngine: CKSyncEngine
    ) async -> CKSyncEngine.RecordZoneChangeBatch? {
        let (counters, fields) = await snapshot()
        let scope = context.options.scope
        let pending = syncEngine.state.pendingRecordZoneChanges.filter { scope.contains($0) }
        return await CKSyncEngine.RecordZoneChangeBatch(pendingChanges: pending) { id in
            if let record = Self.buildRecord(id, counters: counters, fields: fields) { return record }
            syncEngine.state.remove(pendingRecordZoneChanges: [.saveRecord(id)])
            return nil
        }
    }

    private func snapshot() -> ([Counter], [String: Data]) {
        (store.counters, state.systemFields)
    }

    private func handle(_ event: CKSyncEngine.Event, _ engine: CKSyncEngine) {
        let shared = engine.database.databaseScope == .shared
        switch event {
        case .stateUpdate(let update):
            if shared { state.sharedEngine = update.stateSerialization } else { state.privateEngine = update.stateSerialization }
            saveState()
        case .accountChange(let change):
            switch change.changeType {
            case .signOut, .switchAccounts: accountLeft()
            default: break
            }
        case .fetchedDatabaseChanges(let fetched):
            for deletion in fetched.deletions { zoneDeleted(deletion.zoneID, shared: shared, reason: deletion.reason) }
        case .fetchedRecordZoneChanges(let fetched):
            applyFetched(
                fetched.modifications.map(\.record),
                deletions: fetched.deletions.map { ($0.recordID, $0.recordType) },
                shared: shared, engine: engine)
        case .sentDatabaseChanges(let sent):
            for zone in sent.deletedZoneIDs { forgetFields(in: zone) }
            for failure in sent.failedZoneSaves { log.error("Zone not saved: \(failure.error.localizedDescription)") }
        case .sentRecordZoneChanges(let sent):
            applySent(sent, engine: engine, shared: shared)
        default:
            break
        }
    }

    // MARK: Receiving

    private func applyFetched(
        _ records: [CKRecord], deletions: [(CKRecord.ID, CKRecord.RecordType)], shared: Bool, engine: CKSyncEngine
    ) {
        let role: ShareRole = shared ? .guest : .owner
        for record in records { remember(record) }

        for record in records where record.recordType == Self.counterType {
            guard let id = Self.counterID(of: record.recordID.zoneID) else { continue }
            // A save of ours still waiting to go out is newer than anything the server has.
            if engine.state.pendingRecordZoneChanges.contains(.saveRecord(record.recordID)) { continue }
            if shared { state.guestOwners[id.uuidString] = record.recordID.zoneID.ownerName; saveState() }
            store.applyRemote(
                RemoteCounter(
                    id: id,
                    title: record["title"] as? String ?? "",
                    date: record["date"] as? Date ?? .now,
                    mode: CounterMode(rawValue: record["mode"] as? String ?? "") ?? .countdown,
                    countTodayAsDayOne: (record["countTodayAsDayOne"] as? Int64 ?? 0) != 0,
                    milestoneEvery: (record["milestoneEvery"] as? Int64).map(Int.init),
                    createdAt: record["createdAt"] as? Date ?? .now),
                role: role)
            for note in orphanNotes.removeValue(forKey: id) ?? [] { _ = store.applyRemote(note, counterID: id) }
        }

        for record in records where record.recordType == Self.noteType {
            guard let counterID = Self.counterID(of: record.recordID.zoneID),
                  let id = UUID(uuidString: record.recordID.recordName) else { continue }
            if engine.state.pendingRecordZoneChanges.contains(.saveRecord(record.recordID)) { continue }
            let note = RemoteNote(
                id: id, text: record["text"] as? String ?? "",
                done: (record["done"] as? Int64 ?? 0) != 0, order: record["order"] as? Double ?? 0)
            if !store.applyRemote(note, counterID: counterID) {
                orphanNotes[counterID, default: []].append(note)
            }
        }

        if !shared {
            for case let share as CKShare in records {
                if let id = Self.counterID(of: share.recordID.zoneID) { applyOwnerShare(share, counterID: id) }
            }
        }

        for (recordID, type) in deletions {
            guard let counterID = Self.counterID(of: recordID.zoneID) else { continue }
            state.systemFields[key(recordID)] = nil
            if type == Self.noteType, let id = UUID(uuidString: recordID.recordName) {
                store.applyRemoteNoteDeletion(id, counterID: counterID)
            } else if type == CKRecord.SystemType.share {
                // The share is gone: the owner stopped sharing, or this guest was removed.
                if shared { store.removeRemote(counterID, role: .guest) } else { stopSharing(id: counterID) }
            }
        }
        saveState()
    }

    /// Guests count against the limit once invited, the owner's phone keeps the line at five.
    private func applyOwnerShare(_ share: CKShare, counterID: UUID) {
        let guests = share.participants.filter { $0.role != .owner && $0.acceptanceStatus != .removed }
        store.setGuestCount(counterID, guests.count)
        guard guests.count >= Self.guestLimit else { return }
        var changed = false
        if share.publicPermission != .none {
            share.publicPermission = .none
            changed = true
        }
        if guests.count > Self.guestLimit {
            for extra in guests.suffix(guests.count - Self.guestLimit) { share.removeParticipant(extra) }
            changed = true
        }
        guard changed else { return }
        let database = container.privateCloudDatabase
        Task {
            do {
                _ = try await database.modifyRecords(saving: [share], deleting: [])
            } catch {
                log.error("Guest limit not applied: \(error.localizedDescription)")
            }
        }
    }

    private func zoneDeleted(_ zoneID: CKRecordZone.ID, shared: Bool, reason: CKDatabase.DatabaseChange.Deletion.Reason) {
        guard let id = Self.counterID(of: zoneID) else { return }
        forgetFields(in: zoneID)
        if shared {
            store.removeRemote(id, role: .guest)
            state.guestOwners[id.uuidString] = nil
            saveState()
        } else if reason == .encryptedDataReset {
            store.endSharing(id: id)
        } else {
            // Deleted from another device of this account.
            store.removeRemote(id, role: .owner)
        }
    }

    private func accountLeft() {
        state = CloudState()
        saveState()
        privateEngine = nil
        sharedEngine = nil
        store.dropSharing()
    }

    // MARK: Sending

    private func applySent(_ sent: CKSyncEngine.Event.SentRecordZoneChanges, engine: CKSyncEngine, shared: Bool) {
        for record in sent.savedRecords { remember(record) }
        for id in sent.deletedRecordIDs { state.systemFields[key(id)] = nil }
        for failure in sent.failedRecordSaves {
            let id = failure.record.recordID
            switch failure.error.code {
            case .serverRecordChanged:
                // Someone else saved first. Take the server's stamp, the next send puts our values on top of it.
                if let server = failure.error.serverRecord { remember(server) }
                engine.state.add(pendingRecordZoneChanges: [.saveRecord(id)])
            case .zoneNotFound where !shared:
                engine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: id.zoneID))])
                engine.state.add(pendingRecordZoneChanges: [.saveRecord(id)])
            case .unknownItem:
                state.systemFields[key(id)] = nil
                engine.state.add(pendingRecordZoneChanges: [.saveRecord(id)])
            default:
                // Network and rate limit errors are retried by the engine, the rest has nothing to retry.
                log.error("Record not saved: \(failure.error.localizedDescription)")
            }
        }
        saveState()
    }

    private func dropPending(in zoneID: CKRecordZone.ID, engine: CKSyncEngine) {
        let stale = engine.state.pendingRecordZoneChanges.filter { change in
            switch change {
            case .saveRecord(let id), .deleteRecord(let id): id.zoneID == zoneID
            @unknown default: false
            }
        }
        engine.state.remove(pendingRecordZoneChanges: stale)
    }

    // MARK: Records

    nonisolated static func buildRecord(_ id: CKRecord.ID, counters: [Counter], fields: [String: Data]) -> CKRecord? {
        guard let counterID = counterID(of: id.zoneID), let counter = counters.first(where: { $0.id == counterID })
        else { return nil }
        if id.recordName == counterID.uuidString {
            let record = base(counterType, id, fields)
            record["title"] = counter.title
            record["date"] = counter.date
            record["mode"] = counter.mode.rawValue
            record["countTodayAsDayOne"] = counter.countTodayAsDayOne ? Int64(1) : Int64(0)
            record["milestoneEvery"] = counter.milestoneEvery.map { Int64($0) }
            record["createdAt"] = counter.createdAt
            return record
        }
        guard let noteID = UUID(uuidString: id.recordName),
              let index = counter.notes.firstIndex(where: { $0.id == noteID }) else { return nil }
        let note = counter.notes[index]
        guard !note.text.isEmpty || fields["\(id.zoneID.zoneName)/\(id.recordName)"] != nil else { return nil }
        let record = base(noteType, id, fields)
        record["text"] = note.text
        record["done"] = note.done ? Int64(1) : Int64(0)
        record["order"] = note.order ?? Double(index)
        return record
    }

    private nonisolated static func base(_ type: CKRecord.RecordType, _ id: CKRecord.ID, _ fields: [String: Data]) -> CKRecord {
        if let data = fields["\(id.zoneID.zoneName)/\(id.recordName)"],
           let coder = try? NSKeyedUnarchiver(forReadingFrom: data) {
            coder.requiresSecureCoding = true
            if let record = CKRecord(coder: coder) { return record }
        }
        return CKRecord(recordType: type, recordID: id)
    }

    private func remember(_ record: CKRecord) {
        let coder = NSKeyedArchiver(requiringSecureCoding: true)
        record.encodeSystemFields(with: coder)
        coder.finishEncoding()
        state.systemFields[key(record.recordID)] = coder.encodedData
    }

    private func forgetFields(in zoneID: CKRecordZone.ID) {
        let prefix = zoneID.zoneName + "/"
        state.systemFields = state.systemFields.filter { !$0.key.hasPrefix(prefix) }
        saveState()
    }

    // MARK: Addressing

    private func engine(for role: ShareRole) -> CKSyncEngine? {
        if role == .local { return nil }
        start()
        return role == .owner ? privateEngine : sharedEngine
    }

    private func ownerZoneID(_ id: UUID) -> CKRecordZone.ID {
        CKRecordZone.ID(zoneName: Self.zonePrefix + id.uuidString, ownerName: CKCurrentUserDefaultName)
    }

    private func zoneID(_ id: UUID, _ role: ShareRole) -> CKRecordZone.ID? {
        switch role {
        case .local: nil
        case .owner: ownerZoneID(id)
        case .guest:
            state.guestOwners[id.uuidString].map {
                CKRecordZone.ID(zoneName: Self.zonePrefix + id.uuidString, ownerName: $0)
            }
        }
    }

    private func recordID(_ zoneID: CKRecordZone.ID, _ name: String) -> CKRecord.ID {
        CKRecord.ID(recordName: name, zoneID: zoneID)
    }

    private func key(_ id: CKRecord.ID) -> String {
        "\(id.zoneID.zoneName)/\(id.recordName)"
    }

    nonisolated static func counterID(of zoneID: CKRecordZone.ID) -> UUID? {
        guard zoneID.zoneName.hasPrefix(zonePrefix) else { return nil }
        return UUID(uuidString: String(zoneID.zoneName.dropFirst(zonePrefix.count)))
    }

    // MARK: State file

    private static var stateURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("CloudState.json")
    }

    private static func loadState() -> CloudState {
        guard let data = try? Data(contentsOf: stateURL) else { return CloudState() }
        return (try? JSONDecoder().decode(CloudState.self, from: data)) ?? CloudState()
    }

    private func saveState() {
        do {
            let url = Self.stateURL
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(state).write(to: url, options: .atomic)
        } catch {
            log.fault("Cloud state not saved: \(error.localizedDescription)")
        }
    }
}
