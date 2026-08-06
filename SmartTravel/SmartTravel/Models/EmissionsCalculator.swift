import Foundation

/// CO₂ comparison and trip emissions. Driving uses a selected vehicle's EPA rate when available.
struct EmissionsCalculator: Sendable {
    static let maxDistanceKilometers = 50_000.0

    struct ComparisonRow: Equatable, Identifiable, Sendable {
        let mode: TransportMode
        /// Grams of CO₂ "wasted" vs the alternative mode (floored at 0).
        let gramsWasted: Double

        var id: String { mode.rawValue }
    }

    struct TripEmissions: Equatable, Sendable {
        let grams: Double
        let kind: EmissionsKind
    }

    enum CalculationError: LocalizedError, Equatable {
        case invalidDistance
        case distanceTooLarge

        var errorDescription: String? {
            switch self {
            case .invalidDistance:
                return "Please enter a valid positive distance."
            case .distanceTooLarge:
                return "Distance is too large. Please enter a realistic distance."
            }
        }
    }

    /// Absolute CO₂ for a trip. Prefer vehicle-specific rates for driving when provided.
    static func tripEmissions(
        distanceMeters: Double,
        mode: TransportMode,
        vehicle: VehicleEmissionsProfile? = nil,
        evEstimator: EVEmissionsEstimator = EVEmissionsEstimator()
    ) -> TripEmissions {
        let km = UnitConversion.metersToKilometers(distanceMeters)
        let miles = UnitConversion.metersToMiles(distanceMeters)

        guard km > 0, km.isFinite else {
            return TripEmissions(grams: 0, kind: .flatAverage)
        }

        switch mode {
        case .walking, .transit:
            return TripEmissions(
                grams: km * mode.emissionRateGramsPerKm,
                kind: .flatAverage
            )
        case .driving:
            guard let vehicle else {
                return TripEmissions(
                    grams: km * TransportMode.driving.emissionRateGramsPerKm,
                    kind: .flatAverage
                )
            }

            if vehicle.usesGridEstimate, let kWhPer100 = vehicle.kWhPer100Miles {
                let grams = evEstimator.emissionsGrams(miles: miles, kWhPer100Miles: kWhPer100)
                return TripEmissions(grams: grams, kind: .estimatedGrid)
            }

            // ICE / hybrid / EV without efficiency data: EPA tailpipe g/mi
            return TripEmissions(
                grams: miles * vehicle.co2TailpipeGpm,
                kind: .tailpipe
            )
        }
    }

    /// Grams CO₂ per kilometer for driving given an optional vehicle profile.
    static func drivingGramsPerKilometer(vehicle: VehicleEmissionsProfile?) -> Double {
        guard let vehicle else {
            return TransportMode.driving.emissionRateGramsPerKm
        }
        if vehicle.usesGridEstimate, let kWhPer100 = vehicle.kWhPer100Miles {
            // Convert: (kWh/100mi) * 348 g/kWh / 1.60934 km/mi = g/km
            let gramsPerMile = (kWhPer100 / 100.0) * EVEmissionsEstimator.defaultGramsPerKWh
            return UnitConversion.gramsPerMileToGramsPerKm(gramsPerMile)
        }
        return UnitConversion.gramsPerMileToGramsPerKm(vehicle.co2TailpipeGpm)
    }

    /// Calculates CO₂ waste of `chosenMode` relative to every other mode.
    static func compare(
        distanceKilometers: Double,
        chosenMode: TransportMode,
        vehicle: VehicleEmissionsProfile? = nil
    ) throws -> [ComparisonRow] {
        guard distanceKilometers.isFinite, distanceKilometers > 0 else {
            throw CalculationError.invalidDistance
        }
        guard distanceKilometers <= maxDistanceKilometers else {
            throw CalculationError.distanceTooLarge
        }

        let meters = distanceKilometers * 1000.0
        let chosenCO2 = tripEmissions(
            distanceMeters: meters,
            mode: chosenMode,
            vehicle: chosenMode == .driving ? vehicle : nil
        ).grams

        return TransportMode.allCases
            .filter { $0 != chosenMode }
            .map { mode in
                let alt = tripEmissions(
                    distanceMeters: meters,
                    mode: mode,
                    vehicle: mode == .driving ? vehicle : nil
                ).grams
                let diff = chosenCO2 - alt
                return ComparisonRow(mode: mode, gramsWasted: max(diff, 0))
            }
    }

    /// Absolute CO₂ for a mode over a given distance (flat rates unless vehicle provided for driving).
    static func emissionsGrams(
        distanceKilometers: Double,
        mode: TransportMode,
        vehicle: VehicleEmissionsProfile? = nil
    ) -> Double {
        tripEmissions(
            distanceMeters: distanceKilometers * 1000.0,
            mode: mode,
            vehicle: mode == .driving ? vehicle : nil
        ).grams
    }
}
