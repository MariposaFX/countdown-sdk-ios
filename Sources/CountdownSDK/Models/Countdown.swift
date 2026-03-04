import Foundation
import GRDB

/// Local cache record for a countdown, matching the server's Countdown model.
public struct Countdown: Codable, Identifiable, Equatable, FetchableRecord, PersistableRecord {
    public static let databaseTableName = "countdown"

    public var id: String
    public var name: String
    public var startDate: Date
    public var endDate: Date
    public var notes: String?
    public var allDay: Bool
    public var countdownFormat: String
    public var groupId: String?
    public var ownerId: String
    public var myRole: String?
    public var updatedAt: Date
    public var createdAt: Date

    public init(
        id: String,
        name: String,
        startDate: Date,
        endDate: Date,
        notes: String? = nil,
        allDay: Bool = false,
        countdownFormat: String = "count_all",
        groupId: String? = nil,
        ownerId: String,
        myRole: String? = nil,
        updatedAt: Date,
        createdAt: Date
    ) {
        self.id = id
        self.name = name
        self.startDate = startDate
        self.endDate = endDate
        self.notes = notes
        self.allDay = allDay
        self.countdownFormat = countdownFormat
        self.groupId = groupId
        self.ownerId = ownerId
        self.myRole = myRole
        self.updatedAt = updatedAt
        self.createdAt = createdAt
    }
}
