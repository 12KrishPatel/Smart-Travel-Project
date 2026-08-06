import Foundation

/// Supported travel modes for routing and CO₂ comparison.
/// Cycling was dropped: MapKit has no bike directions and emissions match walking (0 g/km).
enum TransportMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case driving
    case walking
    case transit

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .driving: return "Driving"
        case .walking: return "Walking"
        case .transit: return "Transit"
        }
    }

    /// Grams of CO₂ per kilometer.
    var emissionRateGramsPerKm: Double {
        switch self {
        case .driving: return 192
        case .transit: return 105
        case .walking: return 0
        }
    }
}
