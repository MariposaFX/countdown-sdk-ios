import Foundation

/// Errors from countdown-service API calls.
public enum CountdownServiceError: Error, LocalizedError {
    case httpError(statusCode: Int, message: String)
    case networkError(Error)
    case decodingError(Error)
    case unauthenticated
    case invalidURL

    public var errorDescription: String? {
        switch self {
        case .httpError(let code, let message): return "HTTP \(code): \(message)"
        case .networkError(let error): return "Network error: \(error.localizedDescription)"
        case .decodingError(let error): return "Decoding error: \(error.localizedDescription)"
        case .unauthenticated: return "Not authenticated"
        case .invalidURL: return "Invalid URL"
        }
    }
}

/// HTTP client for countdown-service. Decoupled from MariposaSDK — accepts a token provider closure.
public final class CountdownAPIClient {
    private let serviceURL: URL
    private let accessTokenProvider: () async -> String?
    private let session: URLSession

    public init(serviceURL: URL, accessTokenProvider: @escaping () async -> String?) {
        self.serviceURL = serviceURL
        self.accessTokenProvider = accessTokenProvider
        self.session = URLSession.shared
    }

    // MARK: - Countdowns

    public func fetchCountdowns() async throws -> [ServerCountdown] {
        let data = try await request(method: "GET", path: "/api/countdowns")
        let response = try decode(ListCountdownsResponse.self, from: data)
        return response.countdowns
    }

    public func createCountdown(_ input: CreateCountdownInput) async throws -> ServerCountdown {
        let body = try JSONEncoder().encode(input)
        let data = try await request(method: "POST", path: "/api/countdowns", body: body)
        return try decode(ServerCountdown.self, from: data)
    }

    public func updateCountdown(id: String, _ input: UpdateCountdownInput) async throws -> ServerCountdown {
        let body = try JSONEncoder().encode(input)
        let data = try await request(method: "PUT", path: "/api/countdowns/\(id)", body: body)
        return try decode(ServerCountdown.self, from: data)
    }

    public func deleteCountdown(id: String) async throws {
        _ = try await request(method: "DELETE", path: "/api/countdowns/\(id)")
    }

    // MARK: - Migration

    public func migrateCountdowns(_ items: [MigrateCountdownInput]) async throws -> MigrateResponse {
        let payload = ["countdowns": items]
        let body = try JSONEncoder().encode(payload)
        let data = try await request(method: "POST", path: "/api/countdowns/migrate", body: body)
        return try decode(MigrateResponse.self, from: data)
    }

    // MARK: - Health

    public func checkHealth() async throws -> HealthResponse {
        let data = try await request(method: "GET", path: "/api/health", authenticated: false)
        return try decode(HealthResponse.self, from: data)
    }

    // MARK: - Private

    private func request(method: String, path: String, body: Data? = nil, authenticated: Bool = true) async throws -> Data {
        guard let url = URL(string: path, relativeTo: serviceURL) else {
            throw CountdownServiceError.invalidURL
        }

        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 15

        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        if authenticated {
            guard let token = await accessTokenProvider() else {
                throw CountdownServiceError.unauthenticated
            }
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            throw CountdownServiceError.networkError(error)
        }

        guard let http = response as? HTTPURLResponse else {
            throw CountdownServiceError.networkError(
                NSError(domain: "CountdownSDK", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid response"])
            )
        }

        guard (200...299).contains(http.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "Unknown error"
            if http.statusCode == 401 {
                throw CountdownServiceError.unauthenticated
            }
            throw CountdownServiceError.httpError(statusCode: http.statusCode, message: message)
        }

        return data
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        let decoder = JSONDecoder()
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw CountdownServiceError.decodingError(error)
        }
    }
}
