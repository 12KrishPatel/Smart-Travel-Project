import Foundation
import SwiftUI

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

    /// Brand tint for mode chips, bar comparisons, and map polylines.
    var tint: Color {
        switch self {
        case .driving: return Color(red: 0.7686, green: 0.3333, blue: 0.2275) // #C4553A
        case .transit: return Color(red: 0.8784, green: 0.6275, blue: 0.2353) // #E0A03C
        case .walking: return Color(red: 0.1490, green: 0.5216, blue: 0.3725) // #26855F
        }
    }

    var symbolName: String {
        switch self {
        case .driving: return "car.fill"
        case .walking: return "figure.walk"
        case .transit: return "bus.fill"
        }
    }

    var emoji: String {
        switch self {
        case .driving: return "🚗"
        case .walking: return "🚶"
        case .transit: return "🚌"
        }
    }
}
