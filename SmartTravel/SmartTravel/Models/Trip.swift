import Foundation
import SwiftData

enum TripSource: String, Codable, CaseIterable, Sendable {
    case routePlanner
    case manual

    var displayName: String {
        switch self {
        case .routePlanner: return "Route planner"
        case .manual: return "Manual"
        }
    }
}

enum EmissionsKind: String, Codable, CaseIterable, Sendable {
    /// EPA tailpipe grams for ICE / hybrid (or ~0 EV tailpipe when not using grid estimate).
    case tailpipe
    /// Upstream/grid estimate for EVs (eGRID-based).
    case estimatedGrid
    /// Flat mode average when no vehicle is selected.
    case flatAverage

    var displayName: String {
        switch self {
        case .tailpipe: return "Tailpipe"
        case .estimatedGrid: return "Estimated grid emissions"
        case .flatAverage: return "Average estimate (no vehicle)"
        }
    }
}

/// On-device trip log. Not synced to the backend scaffold yet — local-only by design.
@Model
final class Trip {
    var date: Date
    var distanceMeters: Double
    var modeRaw: String
    var co2Grams: Double
    var emissionsKindRaw: String
    var sourceRaw: String
    var vehicle: Vehicle?
    /// Human-readable place names, populated when logged from the Map tab. Manual entries leave these nil.
    var originName: String?
    var destinationName: String?

    init(
        date: Date = .now,
        distanceMeters: Double,
        mode: TransportMode,
        co2Grams: Double,
        emissionsKind: EmissionsKind,
        source: TripSource,
        vehicle: Vehicle? = nil,
        originName: String? = nil,
        destinationName: String? = nil
    ) {
        self.date = date
        self.distanceMeters = distanceMeters
        self.modeRaw = mode.rawValue
        self.co2Grams = co2Grams
        self.emissionsKindRaw = emissionsKind.rawValue
        self.sourceRaw = source.rawValue
        self.vehicle = vehicle
        self.originName = originName
        self.destinationName = destinationName
    }

    var mode: TransportMode {
        get { TransportMode(rawValue: modeRaw) ?? .driving }
        set { modeRaw = newValue.rawValue }
    }

    var emissionsKind: EmissionsKind {
        get { EmissionsKind(rawValue: emissionsKindRaw) ?? .flatAverage }
        set { emissionsKindRaw = newValue.rawValue }
    }

    var source: TripSource {
        get { TripSource(rawValue: sourceRaw) ?? .manual }
        set { sourceRaw = newValue.rawValue }
    }

    var distanceKilometers: Double { distanceMeters / 1000.0 }
    var distanceMiles: Double { distanceMeters / UnitConversion.metersPerMile }
    var co2Kilograms: Double { co2Grams / 1000.0 }
}
