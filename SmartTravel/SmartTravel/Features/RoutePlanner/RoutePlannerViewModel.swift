import CoreLocation
import Foundation
import MapKit
import SwiftUI

@MainActor
final class RoutePlannerViewModel: ObservableObject {
    @Published var originText = ""
    @Published var destinationText = ""
    @Published var mode: TransportMode = .driving
    @Published var route: RouteResult?
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var activeField: AddressField = .origin

    enum AddressField {
        case origin
        case destination
    }

    let originSearch = PlaceSearchService()
    let destinationSearch = PlaceSearchService()

    private let routingService: any RoutingService

    init(routingService: any RoutingService = MapKitRoutingService()) {
        self.routingService = routingService
    }

    var completions: [MKLocalSearchCompletion] {
        switch activeField {
        case .origin: return originSearch.completions
        case .destination: return destinationSearch.completions
        }
    }

    func onOriginChanged(_ text: String) {
        originText = text
        activeField = .origin
        originSearch.updateQuery(text)
    }

    func onDestinationChanged(_ text: String) {
        destinationText = text
        activeField = .destination
        destinationSearch.updateQuery(text)
    }

    func selectCompletion(_ completion: MKLocalSearchCompletion) {
        let title = completion.title
        let subtitle = completion.subtitle
        let combined = subtitle.isEmpty ? title : "\(title), \(subtitle)"
        switch activeField {
        case .origin:
            originText = combined
            originSearch.clear()
        case .destination:
            destinationText = combined
            destinationSearch.clear()
        }
    }

    func calculateRoute() async {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        do {
            let result = try await routingService.calculateRoute(
                origin: originText,
                destination: destinationText,
                mode: mode
            )
            route = result
        } catch {
            route = nil
            errorMessage = error.localizedDescription
        }
    }
}
