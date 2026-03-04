import Foundation
import GRDB

/// Direct share on a countdown item.
public struct CountdownShareRecord: Codable, Equatable, FetchableRecord, PersistableRecord {
    public static let databaseTableName = "countdown_share"

    public var countdownId: String
    public var userId: String
    public var email: String?
    public var role: String

    public init(countdownId: String, userId: String, email: String? = nil, role: String = "viewer") {
        self.countdownId = countdownId
        self.userId = userId
        self.email = email
        self.role = role
    }
}
