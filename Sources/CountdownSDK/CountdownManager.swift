import Foundation
import Combine

/// Sync status for the countdown service connection.
public enum SyncStatus: Equatable {
    case idle
    case syncing
    case error(String)
}

/// Main public interface for the CountdownSDK.
/// Manages server sync, local GRDB cache, and offline write queue.
@MainActor
public final class CountdownManager: ObservableObject {
    @Published public private(set) var countdowns: [Countdown] = []
    @Published public private(set) var syncStatus: SyncStatus = .idle
    @Published public private(set) var lastSyncDate: Date?
    @Published public private(set) var pendingWriteCount: Int = 0

    private let apiClient: CountdownAPIClient
    private let store: CountdownStore
    private let iso8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    public init(serviceURL: URL, accessTokenProvider: @escaping () async -> String?, appGroupIdentifier: String) {
        self.apiClient = CountdownAPIClient(serviceURL: serviceURL, accessTokenProvider: accessTokenProvider)

        // Store database in App Group container for widget/watch access
        let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier)
        let dbPath = containerURL?.appendingPathComponent("countdown-cache.sqlite").path
            ?? NSTemporaryDirectory().appending("countdown-cache.sqlite")

        do {
            self.store = try CountdownStore(path: dbPath)
        } catch {
            // Fall back to temp directory if App Group fails
            guard let fallbackStore = try? CountdownStore(path: NSTemporaryDirectory().appending("countdown-cache.sqlite")) else {
                fatalError("CountdownStore: unable to initialize in App Group or temp directory: \(error)")
            }
            self.store = fallbackStore
        }

        // Load cached data immediately
        loadFromCache()
    }

    // MARK: - Sync

    /// Fetch countdowns from server and replace the local cache.
    public func sync() async {
        syncStatus = .syncing
        do {
            let serverCountdowns = try await apiClient.fetchCountdowns()
            let localCountdowns = try serverCountdowns.map { try mapServerCountdown($0) }

            // Replace cached countdowns
            try store.replaceAllCountdowns(localCountdowns)

            // Replace cached shares and groups
            var allShares: [CountdownShareRecord] = []
            var allGroups: [CountdownGroupRecord] = []
            var allMembers: [CountdownGroupMemberRecord] = []
            var seenGroups = Set<String>()

            for sc in serverCountdowns {
                if let shares = sc.shares {
                    allShares.append(contentsOf: shares.map {
                        CountdownShareRecord(countdownId: $0.countdownId, userId: $0.userId, role: $0.role)
                    })
                }
                if let group = sc.group, !seenGroups.contains(group.id) {
                    seenGroups.insert(group.id)
                    allGroups.append(CountdownGroupRecord(
                        id: group.id, name: group.name, ownerId: group.ownerId,
                        calendarEnabled: group.calendarEnabled,
                        calendarPublisherId: group.calendarPublisherId
                    ))
                    if let members = group.members {
                        allMembers.append(contentsOf: members.map {
                            CountdownGroupMemberRecord(groupId: $0.groupId, userId: $0.userId, role: $0.role)
                        })
                    }
                }
            }

            try store.replaceAllShares(allShares)
            try store.replaceAllGroups(allGroups, members: allMembers)

            // Replay pending writes
            await replayPendingWrites()

            loadFromCache()
            lastSyncDate = Date()
            syncStatus = .idle
        } catch let error as CountdownServiceError where error == .unauthenticated {
            syncStatus = .error("Not authenticated")
        } catch {
            syncStatus = .error(error.localizedDescription)
        }
    }

    // MARK: - CRUD

    public func create(name: String, startDate: Date, endDate: Date, notes: String? = nil,
                       allDay: Bool = false, countdownFormat: String = "count_all") async throws {
        let input = CreateCountdownInput(
            name: name,
            startDate: iso8601.string(from: startDate),
            endDate: iso8601.string(from: endDate),
            notes: notes,
            allDay: allDay,
            countdownFormat: countdownFormat
        )
        _ = try await apiClient.createCountdown(input)
        await sync()
    }

    public func update(id: String, name: String? = nil, startDate: Date? = nil, endDate: Date? = nil,
                       notes: String? = nil, allDay: Bool? = nil, countdownFormat: String? = nil) async throws {
        let input = UpdateCountdownInput(
            name: name,
            startDate: startDate.map { iso8601.string(from: $0) },
            endDate: endDate.map { iso8601.string(from: $0) },
            notes: notes,
            allDay: allDay,
            countdownFormat: countdownFormat
        )
        _ = try await apiClient.updateCountdown(id: id, input)
        await sync()
    }

    public func delete(id: String) async throws {
        try await apiClient.deleteCountdown(id: id)
        await sync()
    }

    // MARK: - Migration

    /// One-time bulk upload from Core Data to countdown-service.
    public func migrateFromCoreData(items: [MigrateCountdownInput]) async throws {
        guard !items.isEmpty else { return }
        _ = try await apiClient.migrateCountdowns(items)
        await sync()
    }

    // MARK: - Health

    public func checkHealth() async throws -> HealthResponse {
        try await apiClient.checkHealth()
    }

    // MARK: - Debug Actions

    /// Clear all cached data.
    public func clearCache() throws {
        try store.clearAll()
        loadFromCache()
    }

    // MARK: - Private

    private func loadFromCache() {
        do {
            countdowns = try store.allCountdowns()
            pendingWriteCount = try store.pendingWriteCount()
        } catch {
            countdowns = []
            pendingWriteCount = 0
        }
    }

    private func mapServerCountdown(_ sc: ServerCountdown) throws -> Countdown {
        guard let startDate = iso8601.date(from: sc.startDate),
              let endDate = iso8601.date(from: sc.endDate),
              let updatedAt = iso8601.date(from: sc.updatedAt),
              let createdAt = iso8601.date(from: sc.createdAt) else {
            throw CountdownServiceError.decodingError(
                NSError(domain: "CountdownSDK", code: -2,
                        userInfo: [NSLocalizedDescriptionKey: "Invalid date format in server response for countdown \(sc.id)"])
            )
        }
        return Countdown(
            id: sc.id,
            name: sc.name,
            startDate: startDate,
            endDate: endDate,
            notes: sc.notes,
            allDay: sc.allDay,
            countdownFormat: sc.countdownFormat,
            groupId: sc.groupId,
            ownerId: sc.userId,
            myRole: nil,
            updatedAt: updatedAt,
            createdAt: createdAt
        )
    }

    private func replayPendingWrites() async {
        guard let writes = try? store.dequeuePendingWrites(), !writes.isEmpty else { return }
        for write in writes {
            guard let id = write.id else { continue }
            // Best-effort replay; failures stay queued for next sync
            do {
                var body: Data?
                if let bodyString = write.body {
                    body = bodyString.data(using: .utf8)
                }
                _ = try await rawRequest(method: write.method, path: write.path, body: body)
                try store.deletePendingWrite(id: id)
            } catch {
                // Leave in queue for retry
            }
        }
        pendingWriteCount = (try? store.pendingWriteCount()) ?? 0
    }

    private func rawRequest(method: String, path: String, body: Data?) async throws -> Data {
        // Delegate to API client for raw requests during replay
        switch method {
        case "POST":
            if path.hasSuffix("/migrate") {
                // Skip re-migration during replay
                return Data()
            }
            guard let body else { return Data() }
            let input = try JSONDecoder().decode(CreateCountdownInput.self, from: body)
            _ = try await apiClient.createCountdown(input)
        case "PUT":
            guard let body, let id = path.split(separator: "/").last.map(String.init), !id.isEmpty else { return Data() }
            let input = try JSONDecoder().decode(UpdateCountdownInput.self, from: body)
            _ = try await apiClient.updateCountdown(id: id, input)
        case "DELETE":
            guard let id = path.split(separator: "/").last.map(String.init), !id.isEmpty else { return Data() }
            try await apiClient.deleteCountdown(id: id)
        default:
            break
        }
        return Data()
    }
}

// Equatable conformance for CountdownServiceError
extension CountdownServiceError: Equatable {
    public static func == (lhs: CountdownServiceError, rhs: CountdownServiceError) -> Bool {
        switch (lhs, rhs) {
        case (.unauthenticated, .unauthenticated): return true
        case (.invalidURL, .invalidURL): return true
        case (.httpError(let a, _), .httpError(let b, _)): return a == b
        default: return false
        }
    }
}
