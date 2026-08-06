import Foundation

/// Pure value type used by emissions math (keeps calculator independent of SwiftData).
struct VehicleEmissionsProfile: Equatable, Sendable {
    var co2TailpipeGpm: Double
    var isElectric: Bool
    var isPHEV: Bool
    var kWhPer100Miles: Double?
    var year: Int

    var usesGridEstimate: Bool {
        isElectric && (kWhPer100Miles ?? 0) > 0
    }
}

enum UnitConversion {
    static let metersPerMile = 1609.344
    static let kilometersPerMile = 1.60934

    static func metersToMiles(_ meters: Double) -> Double {
        meters / metersPerMile
    }

    static func metersToKilometers(_ meters: Double) -> Double {
        meters / 1000.0
    }

    static func gramsPerMileToGramsPerKm(_ gpm: Double) -> Double {
        gpm / kilometersPerMile
    }

    static func gramsPerKmToGramsPerMile(_ gpkm: Double) -> Double {
        gpkm * kilometersPerMile
    }
}
