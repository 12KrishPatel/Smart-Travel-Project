import CoreLocation
import Foundation
import MapKit

/// On-device routing via MapKit (replaces Google Directions).
final class MapKitRoutingService: RoutingService, @unchecked Sendable {
    func calculateRoute(
        origin: String,
        destination: String,
        mode: TransportMode
    ) async throws -> RouteResult {
        let originText = origin.trimmingCharacters(in: .whitespacesAndNewlines)
        let destinationText = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !originText.isEmpty, !destinationText.isEmpty else {
            throw RoutingError.emptyOriginOrDestination
        }

        let originItem = try await mapItem(for: originText)
        let destinationItem = try await mapItem(for: destinationText)

        return try await calculateRoute(origin: originItem, destination: destinationItem, mode: mode)
    }

    /// Routes between two already-resolved map items, bypassing free-text geocoding entirely.
    func calculateRoute(
        origin: MKMapItem,
        destination: MKMapItem,
        mode: TransportMode
    ) async throws -> RouteResult {
        let request = MKDirections.Request()
        request.source = origin
        request.destination = destination
        request.transportType = mode.mapKitTransportType
        request.requestsAlternateRoutes = false

        let directions = MKDirections(request: request)
        let response: MKDirections.Response
        do {
            response = try await directions.calculate()
        } catch {
            throw RoutingError.directionsFailed(error.localizedDescription)
        }

        guard let route = response.routes.first else {
            throw RoutingError.noRouteFound
        }

        return RouteResult(
            origin: origin.name ?? "Current Location",
            destination: destination.name ?? "Destination",
            mode: mode,
            distanceMeters: route.distance,
            expectedTravelTime: route.expectedTravelTime,
            coordinates: route.polyline.coordinates
        )
    }

    private func mapItem(for query: String) async throws -> MKMapItem {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        let search = MKLocalSearch(request: request)
        let response: MKLocalSearch.Response
        do {
            response = try await search.start()
        } catch {
            throw RoutingError.geocodingFailed(query)
        }
        guard let item = response.mapItems.first else {
            throw RoutingError.geocodingFailed(query)
        }
        return item
    }
}

extension TransportMode {
    var mapKitTransportType: MKDirectionsTransportType {
        switch self {
        case .driving: return .automobile
        case .walking: return .walking
        case .transit: return .transit
        }
    }
}

private extension MKPolyline {
    var coordinates: [CLLocationCoordinate2D] {
        var coords = Array(
            repeating: kCLLocationCoordinate2DInvalid,
            count: pointCount
        )
        getCoordinates(&coords, range: NSRange(location: 0, length: pointCount))
        return coords.filter { CLLocationCoordinate2DIsValid($0) }
    }
}
