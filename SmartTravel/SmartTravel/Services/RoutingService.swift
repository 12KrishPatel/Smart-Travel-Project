import CoreLocation
import Foundation
import MapKit

/// Abstraction over route calculation so ViewModels stay decoupled from MapKit.
protocol RoutingService: Sendable {
    func calculateRoute(
        origin: String,
        destination: String,
        mode: TransportMode
    ) async throws -> RouteResult

    /// Routes between two already-resolved map items. Preferred whenever both endpoints came from
    /// a search completion (via `PlaceSearchService.resolve(_:)`) — it skips the free-text
    /// `MKLocalSearch` re-geocoding step that can otherwise land on the wrong nearby place for
    /// category-style completions (e.g. "Coffee", "Search Nearby").
    func calculateRoute(
        origin: MKMapItem,
        destination: MKMapItem,
        mode: TransportMode
    ) async throws -> RouteResult
}

enum RoutingError: LocalizedError, Equatable {
    case emptyOriginOrDestination
    case geocodingFailed(String)
    case noRouteFound
    case directionsFailed(String)

    var errorDescription: String? {
        switch self {
        case .emptyOriginOrDestination:
            return "Origin and destination are required."
        case .geocodingFailed(let place):
            return "Could not find “\(place)”."
        case .noRouteFound:
            return "No route found for this mode. Transit coverage can be limited outside major cities."
        case .directionsFailed(let message):
            return message
        }
    }
}
