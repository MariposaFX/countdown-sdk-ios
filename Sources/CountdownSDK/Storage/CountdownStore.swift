import Foundation
import GRDB

/// Manages the local GRDB cache for countdown data.
public final class CountdownStore {
    private let dbQueue: DatabaseQueue

    /// Initialize with an explicit database path (e.g. in App Group container).
    public init(path: String) throws {
        dbQueue = try DatabaseQueue(path: path)
        try createTables()
    }

    /// Initialize with an in-memory database (for testing).
    public init() throws {
        dbQueue = try DatabaseQueue()
        try createTables()
    }

    // MARK: - Schema

    private func createTables() throws {
        try dbQueue.write { db in
            try db.create(table: "countdown", ifNotExists: true) { t in
                t.primaryKey("id", .text)
                t.column("name", .text).notNull()
                t.column("startDate", .text).notNull()
                t.column("endDate", .text).notNull()
                t.column("notes", .text)
                t.column("allDay", .boolean).notNull().defaults(to: false)
                t.column("countdownFormat", .text).notNull().defaults(to: "count_all")
                t.column("groupId", .text)
                t.column("ownerId", .text).notNull()
                t.column("myRole", .text)
                t.column("updatedAt", .text).notNull()
                t.column("createdAt", .text).notNull()
            }

            try db.create(table: "countdown_share", ifNotExists: true) { t in
                t.column("countdownId", .text).notNull()
                t.column("userId", .text).notNull()
                t.column("email", .text)
                t.column("role", .text).notNull().defaults(to: "viewer")
                t.primaryKey(["countdownId", "userId"])
            }

            try db.create(table: "countdown_group", ifNotExists: true) { t in
                t.primaryKey("id", .text)
                t.column("name", .text).notNull()
                t.column("ownerId", .text).notNull()
                t.column("myRole", .text).notNull().defaults(to: "viewer")
                t.column("calendarEnabled", .boolean).notNull().defaults(to: false)
                t.column("calendarPublisherId", .text)
            }

            try db.create(table: "countdown_group_member", ifNotExists: true) { t in
                t.column("groupId", .text).notNull()
                t.column("userId", .text).notNull()
                t.column("email", .text)
                t.column("role", .text).notNull().defaults(to: "viewer")
                t.primaryKey(["groupId", "userId"])
            }

            try db.create(table: "pending_write", ifNotExists: true) { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("method", .text).notNull()
                t.column("path", .text).notNull()
                t.column("body", .text)
                t.column("createdAt", .text).notNull()
                t.column("retryCount", .integer).defaults(to: 0)
            }

            try db.create(table: "calendar_mapping", ifNotExists: true) { t in
                t.primaryKey("countdownId", .text)
                t.column("groupId", .text).notNull()
                t.column("calendarEventId", .text).notNull()
                t.column("calendarId", .text).notNull()
            }
        }
    }

    // MARK: - Countdowns

    /// Replace all cached countdowns in a single transaction (fetch-and-replace pattern).
    public func replaceAllCountdowns(_ countdowns: [Countdown]) throws {
        try dbQueue.write { db in
            try Countdown.deleteAll(db)
            for countdown in countdowns {
                try countdown.insert(db)
            }
        }
    }

    /// Fetch all cached countdowns.
    public func allCountdowns() throws -> [Countdown] {
        try dbQueue.read { db in
            try Countdown.fetchAll(db)
        }
    }

    /// Count of cached countdowns.
    public func countdownCount() throws -> Int {
        try dbQueue.read { db in
            try Countdown.fetchCount(db)
        }
    }

    // MARK: - Shares

    public func replaceAllShares(_ shares: [CountdownShareRecord]) throws {
        try dbQueue.write { db in
            try CountdownShareRecord.deleteAll(db)
            for share in shares {
                try share.insert(db)
            }
        }
    }

    // MARK: - Groups

    public func replaceAllGroups(_ groups: [CountdownGroupRecord], members: [CountdownGroupMemberRecord]) throws {
        try dbQueue.write { db in
            try CountdownGroupMemberRecord.deleteAll(db)
            try CountdownGroupRecord.deleteAll(db)
            for group in groups {
                try group.insert(db)
            }
            for member in members {
                try member.insert(db)
            }
        }
    }

    // MARK: - Pending Writes

    public func enqueuePendingWrite(method: String, path: String, body: String?) throws {
        try dbQueue.write { db in
            var write = PendingWrite(method: method, path: path, body: body)
            try write.insert(db)
        }
    }

    public func dequeuePendingWrites() throws -> [PendingWrite] {
        try dbQueue.read { db in
            try PendingWrite.order(Column("createdAt").asc).fetchAll(db)
        }
    }

    public func deletePendingWrite(id: Int64) throws {
        try dbQueue.write { db in
            _ = try PendingWrite.deleteOne(db, key: id)
        }
    }

    public func pendingWriteCount() throws -> Int {
        try dbQueue.read { db in
            try PendingWrite.fetchCount(db)
        }
    }

    // MARK: - Maintenance

    /// Delete all cached data (for debug/reset).
    public func clearAll() throws {
        try dbQueue.write { db in
            try Countdown.deleteAll(db)
            try CountdownShareRecord.deleteAll(db)
            try CountdownGroupRecord.deleteAll(db)
            try CountdownGroupMemberRecord.deleteAll(db)
            try PendingWrite.deleteAll(db)
        }
    }
}
