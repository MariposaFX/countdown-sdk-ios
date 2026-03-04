import Foundation
import GRDB

/// Local cache record for a countdown group.
public struct CountdownGroupRecord: Codable, Equatable, FetchableRecord, PersistableRecord {
    public static let databaseTableName = "countdown_group"

    public var id: String
    public var name: String
    public var ownerId: String
    public var myRole: String
    public var calendarEnabled: Bool
    public var calendarPublisherId: String?

    public init(
        id: String,
        name: String,
        ownerId: String,
        myRole: String = "viewer",
        calendarEnabled: Bool = false,
        calendarPublisherId: String? = nil
    ) {
        self.id = id
        self.name = name
        self.ownerId = ownerId
        self.myRole = myRole
        self.calendarEnabled = calendarEnabled
        self.calendarPublisherId = calendarPublisherId
    }
}

/// Membership record for a countdown group.
public struct CountdownGroupMemberRecord: Codable, Equatable, FetchableRecord, PersistableRecord {
    public static let databaseTableName = "countdown_group_member"

    public var groupId: String
    public var userId: String
    public var email: String?
    public var role: String

    public init(groupId: String, userId: String, email: String? = nil, role: String = "viewer") {
        self.groupId = groupId
        self.userId = userId
        self.email = email
        self.role = role
    }
}
