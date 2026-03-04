import Foundation

// MARK: - Responses

/// Health check response from GET /api/health.
public struct HealthResponse: Codable {
    public let status: String
    public let service: String
    public let upstream: String?
}

/// Wrapper for GET /api/countdowns response.
public struct ListCountdownsResponse: Codable {
    public let countdowns: [ServerCountdown]
}

/// Server representation of a countdown with embedded relations.
public struct ServerCountdown: Codable {
    public let id: String
    public let userId: String
    public let name: String
    public let startDate: String
    public let endDate: String
    public let notes: String?
    public let allDay: Bool
    public let countdownFormat: String
    public let groupId: String?
    public let updatedAt: String
    public let createdAt: String
    public let deletedAt: String?
    public let shares: [ServerCountdownShare]?
    public let group: ServerCountdownGroup?
}

public struct ServerCountdownShare: Codable {
    public let id: String
    public let countdownId: String
    public let userId: String
    public let role: String
}

public struct ServerCountdownGroup: Codable {
    public let id: String
    public let name: String
    public let ownerId: String
    public let calendarPublisherId: String?
    public let calendarEnabled: Bool
    public let members: [ServerCountdownGroupMember]?
}

public struct ServerCountdownGroupMember: Codable {
    public let id: String
    public let groupId: String
    public let userId: String
    public let role: String
}

// MARK: - Inputs

public struct CreateCountdownInput: Codable {
    public let name: String
    public let startDate: String
    public let endDate: String
    public let notes: String?
    public let allDay: Bool?
    public let countdownFormat: String?
    public let groupId: String?

    public init(name: String, startDate: String, endDate: String, notes: String? = nil,
                allDay: Bool? = nil, countdownFormat: String? = nil, groupId: String? = nil) {
        self.name = name
        self.startDate = startDate
        self.endDate = endDate
        self.notes = notes
        self.allDay = allDay
        self.countdownFormat = countdownFormat
        self.groupId = groupId
    }
}

public struct UpdateCountdownInput: Codable {
    public let name: String?
    public let startDate: String?
    public let endDate: String?
    public let notes: String?
    public let allDay: Bool?
    public let countdownFormat: String?
    public let groupId: String?

    public init(name: String? = nil, startDate: String? = nil, endDate: String? = nil,
                notes: String? = nil, allDay: Bool? = nil, countdownFormat: String? = nil,
                groupId: String? = nil) {
        self.name = name
        self.startDate = startDate
        self.endDate = endDate
        self.notes = notes
        self.allDay = allDay
        self.countdownFormat = countdownFormat
        self.groupId = groupId
    }
}

/// Input for one-time Core Data migration.
public struct MigrateCountdownInput: Codable {
    public let name: String
    public let startDate: String
    public let endDate: String
    public let notes: String?
    public let allDay: Bool
    public let countdownFormat: String

    public init(name: String, startDate: String, endDate: String, notes: String? = nil,
                allDay: Bool = false, countdownFormat: String = "count_all") {
        self.name = name
        self.startDate = startDate
        self.endDate = endDate
        self.notes = notes
        self.allDay = allDay
        self.countdownFormat = countdownFormat
    }
}

/// Response from the bulk migration endpoint.
public struct MigrateResponse: Codable {
    public let imported: Int
    public let skipped: Int
}
