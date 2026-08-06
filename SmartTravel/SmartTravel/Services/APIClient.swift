import Foundation

/// Stub networking client for future backend features (users, route history).
/// The iOS app does not call the backend for routing today — MapKit handles that on-device.
///
/// When the FastAPI scaffold gains real endpoints, implement these methods with URLSession
/// and Codable models matching the backend contract.
protocol APIClient: Sendable {
    func createUser(displayName: String) async throws -> FutureUser
    func saveRoute(_ route: FutureSavedRoute) async throws -> FutureSavedRoute
    func fetchSavedRoutes(userId: String) async throws -> [FutureSavedRoute]
}

struct FutureUser: Codable, Sendable, Equatable {
    let id: String
    let displayName: String
}

struct FutureSavedRoute: Codable, Sendable, Equatable {
    let id: String?
    let userId: String
    let origin: String
    let destination: String
    let mode: String
    let distanceMeters: Double
    let durationSeconds: Double
}

enum APIClientError: LocalizedError, Equatable {
    case notImplemented

    var errorDescription: String? {
        "Backend API is not implemented yet."
    }
}

/// Default stub that returns 501-style failures until the backend is wired up.
struct StubAPIClient: APIClient {
    func createUser(displayName: String) async throws -> FutureUser {
        throw APIClientError.notImplemented
    }

    func saveRoute(_ route: FutureSavedRoute) async throws -> FutureSavedRoute {
        throw APIClientError.notImplemented
    }

    func fetchSavedRoutes(userId: String) async throws -> [FutureSavedRoute] {
        throw APIClientError.notImplemented
    }
}
