import Foundation
import GRDB

/// Queued offline write, replayed when connectivity is restored.
public struct PendingWrite: Codable, Equatable, FetchableRecord, MutablePersistableRecord {
    public static let databaseTableName = "pending_write"

    public var id: Int64?
    public var method: String
    public var path: String
    public var body: String?
    public var createdAt: Date
    public var retryCount: Int

    public init(method: String, path: String, body: String? = nil, createdAt: Date = Date(), retryCount: Int = 0) {
        self.method = method
        self.path = path
        self.body = body
        self.createdAt = createdAt
        self.retryCount = retryCount
    }

    public mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}
