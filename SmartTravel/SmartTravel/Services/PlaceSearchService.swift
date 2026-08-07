import Combine
import Foundation
import MapKit

/// Address autocomplete via `MKLocalSearchCompleter` (replaces Google Places).
@MainActor
final class PlaceSearchService: NSObject, ObservableObject {
    @Published private(set) var completions: [MKLocalSearchCompletion] = []

    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest, .query]
    }

    func updateQuery(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            completions = []
            completer.queryFragment = ""
            return
        }
        completer.queryFragment = trimmed
    }

    func clear() {
        completions = []
        completer.queryFragment = ""
    }

    /// Resolves a completion to concrete map items via MapKit's own `MKLocalSearch(completion:)`,
    /// instead of re-encoding `title`/`subtitle` into a free-text query. For a specific address or
    /// point of interest this returns exactly one item. For a category-style completion (e.g.
    /// "Coffee", "Search Nearby") it returns the actual nearby matches, so callers can offer a
    /// drill-down instead of guessing — this is what fixes the old "picks the wrong nearby place"
    /// behavior.
    func resolve(_ completion: MKLocalSearchCompletion) async throws -> [MKMapItem] {
        let request = MKLocalSearch.Request(completion: completion)
        let search = MKLocalSearch(request: request)
        let response = try await search.start()
        return response.mapItems
    }
}

extension PlaceSearchService: MKLocalSearchCompleterDelegate {
    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let results = completer.results
        Task { @MainActor in
            self.completions = results
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        Task { @MainActor in
            self.completions = []
        }
    }
}
