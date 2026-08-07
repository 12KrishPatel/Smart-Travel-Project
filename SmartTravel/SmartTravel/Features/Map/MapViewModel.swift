import CoreLocation
import Foundation
import MapKit
import SwiftUI

@MainActor
final class MapViewModel: ObservableObject {
    @Published var destinationText = ""
    @Published var resolvedDestination: MKMapItem?
    @Published var nearbyResults: [MKMapItem] = []
    @Published var routes: [TransportMode: RouteResult] = [:]
    @Published var selectedMode: TransportMode = .driving
    @Published var isLoadingRoutes = false
    @Published var errorMessage: String?
    @Published var activeVehicle: Vehicle?

    let placeSearch = PlaceSearchService()
    private let routingService: any RoutingService

    init(routingService: any RoutingService = MapKitRoutingService()) {
        self.routingService = routingService
    }

    var completions: [MKLocalSearchCompletion] {
        placeSearch.completions
    }

    var hasDestination: Bool {
        resolvedDestination != nil
    }

    var currentRoute: RouteResult? {
        routes[selectedMode]
    }

    /// The two non-selected modes, each with how much CO₂ the chosen mode "wastes" relative to it.
    /// Backs the "SWITCHING SAVES YOU" comparison — moved here from the old `SavingsViewModel`.
    var comparisonRows: [EmissionsCalculator.ComparisonRow] {
        guard let route = currentRoute else { return [] }
        return (try? EmissionsCalculator.compare(
            distanceKilometers: route.distanceKilometers,
            chosenMode: selectedMode,
            vehicle: selectedMode == .driving ? activeVehicle?.emissionsProfile : nil
        )) ?? []
    }

    func kgCO2(for mode: TransportMode) -> Double? {
        guard let route = routes[mode] else { return nil }
        return EmissionsCalculator.tripEmissions(
            distanceMeters: route.distanceMeters,
            mode: mode,
            vehicle: mode == .driving ? activeVehicle?.emissionsProfile : nil
        ).grams / 1000.0
    }

    func updateActiveVehicle(_ vehicle: Vehicle?) {
        activeVehicle = vehicle
    }

    func onDestinationQueryChanged(_ text: String) {
        destinationText = text
        nearbyResults = []
        placeSearch.updateQuery(text)
    }

    /// Resolves a tapped completion via MapKit's own completion search rather than re-encoding
    /// title/subtitle into text. A single resolved place becomes the destination directly; multiple
    /// matches (category-style completions like "Coffee" or "Search Nearby") are surfaced as a
    /// drill-down list instead of silently picking one.
    func selectCompletion(_ completion: MKLocalSearchCompletion, originCoordinate: CLLocationCoordinate2D) async {
        errorMessage = nil
        do {
            let items = try await placeSearch.resolve(completion)
            if items.count <= 1 {
                guard let item = items.first else {
                    errorMessage = "No results for that search."
                    return
                }
                await finalizeDestination(item, originCoordinate: originCoordinate)
            } else {
                nearbyResults = items
            }
        } catch {
            errorMessage = "Could not resolve that place."
        }
    }

    func selectNearbyResult(_ item: MKMapItem, originCoordinate: CLLocationCoordinate2D) async {
        await finalizeDestination(item, originCoordinate: originCoordinate)
    }

    func selectMode(_ mode: TransportMode) {
        selectedMode = mode
    }

    func clearDestination() {
        resolvedDestination = nil
        nearbyResults = []
        routes = [:]
        destinationText = ""
        errorMessage = nil
        placeSearch.clear()
    }

    func openInMaps() {
        resolvedDestination?.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: selectedMode.mapKitLaunchDirectionsMode
        ])
    }

    private func finalizeDestination(_ item: MKMapItem, originCoordinate: CLLocationCoordinate2D) async {
        resolvedDestination = item
        nearbyResults = []
        destinationText = item.name ?? destinationText
        placeSearch.clear()
        await calculateAllRoutes(originCoordinate: originCoordinate)
    }

    /// Fetches routes for all three modes in parallel so mode chips can show duration + kg CO₂
    /// immediately, without waiting for the user to tap each chip.
    private func calculateAllRoutes(originCoordinate: CLLocationCoordinate2D) async {
        guard let destination = resolvedDestination else { return }
        isLoadingRoutes = true
        errorMessage = nil
        defer { isLoadingRoutes = false }

        let origin = MKMapItem(placemark: MKPlacemark(coordinate: originCoordinate))

        async let driving = try? routingService.calculateRoute(origin: origin, destination: destination, mode: .driving)
        async let walking = try? routingService.calculateRoute(origin: origin, destination: destination, mode: .walking)
        async let transit = try? routingService.calculateRoute(origin: origin, destination: destination, mode: .transit)

        let (drivingResult, walkingResult, transitResult) = await (driving, walking, transit)

        var newRoutes: [TransportMode: RouteResult] = [:]
        newRoutes[.driving] = drivingResult
        newRoutes[.walking] = walkingResult
        newRoutes[.transit] = transitResult
        routes = newRoutes

        if newRoutes.isEmpty {
            errorMessage = "No routes found for this destination."
        } else if newRoutes[selectedMode] == nil, let firstAvailable = newRoutes.keys.first {
            selectedMode = firstAvailable
        }
    }

    /// Bounding region for the given coordinates, padded so the content stays clear of the bottom
    /// sheet: the region is enlarged and its center shifted north-to-south so the route lands in
    /// roughly the top `(1 - bottomInsetFraction)` of the screen.
    static func region(for coordinates: [CLLocationCoordinate2D], bottomInsetFraction: Double = 0) -> MKCoordinateRegion? {
        guard !coordinates.isEmpty else { return nil }
        var minLat = coordinates[0].latitude
        var maxLat = coordinates[0].latitude
        var minLon = coordinates[0].longitude
        var maxLon = coordinates[0].longitude
        for c in coordinates {
            minLat = min(minLat, c.latitude)
            maxLat = max(maxLat, c.latitude)
            minLon = min(minLon, c.longitude)
            maxLon = max(maxLon, c.longitude)
        }
        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2,
            longitude: (minLon + maxLon) / 2
        )
        var latitudeDelta = max((maxLat - minLat) * 1.4, 0.02)
        var longitudeDelta = max((maxLon - minLon) * 1.4, 0.02)

        let clampedInset = min(max(bottomInsetFraction, 0), 0.85)
        guard clampedInset > 0 else {
            return MKCoordinateRegion(
                center: center,
                span: MKCoordinateSpan(latitudeDelta: latitudeDelta, longitudeDelta: longitudeDelta)
            )
        }

        let scale = 1 / (1 - clampedInset)
        let expandedLatitudeDelta = latitudeDelta * scale
        let expandedLongitudeDelta = longitudeDelta * scale
        let extraLatitude = expandedLatitudeDelta - latitudeDelta
        latitudeDelta = expandedLatitudeDelta
        longitudeDelta = expandedLongitudeDelta

        let shiftedCenter = CLLocationCoordinate2D(
            latitude: center.latitude - extraLatitude / 2,
            longitude: center.longitude
        )

        return MKCoordinateRegion(
            center: shiftedCenter,
            span: MKCoordinateSpan(latitudeDelta: latitudeDelta, longitudeDelta: longitudeDelta)
        )
    }
}

private extension TransportMode {
    var mapKitLaunchDirectionsMode: String {
        switch self {
        case .driving: return MKLaunchOptionsDirectionsModeDriving
        case .walking: return MKLaunchOptionsDirectionsModeWalking
        case .transit: return MKLaunchOptionsDirectionsModeTransit
        }
    }
}
