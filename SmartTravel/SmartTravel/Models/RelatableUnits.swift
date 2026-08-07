import Foundation

/// Turns raw kg CO₂ figures into relatable, human-scale equivalents.
/// Every generated string is meant to be shown alongside the raw kg number, never in place of it.
struct RelatableUnits: Sendable {
    /// A mature tree absorbs ~22 kg CO₂/year, i.e. ~2.2 kg/month.
    static let kgPerTreeMonth = 2.2

    /// Flat-average driving rate (192 g/km) converted to kg/mile, used when no vehicle is active.
    static let kgPerMileNoVehicle = 0.309

    static func treeMonths(kg: Double) -> Double {
        guard kg.isFinite, kg > 0 else { return 0 }
        return kg / kgPerTreeMonth
    }

    /// Miles of driving avoided for a given amount of CO₂ saved. Uses the active vehicle's own
    /// g/km rate when available (falls back to the flat 192 g/km average otherwise), matching
    /// `EmissionsCalculator.drivingGramsPerKilometer(vehicle:)`.
    static func drivingMilesAvoided(savedKg: Double, vehicle: VehicleEmissionsProfile? = nil) -> Double {
        guard savedKg.isFinite, savedKg > 0 else { return 0 }
        let gramsPerKm = EmissionsCalculator.drivingGramsPerKilometer(vehicle: vehicle)
        let gramsPerMile = UnitConversion.gramsPerKmToGramsPerMile(gramsPerKm)
        let kgPerMile = gramsPerMile / 1000.0
        guard kgPerMile > 0 else { return 0 }
        return savedKg / kgPerMile
    }

    static func treeMonthsText(kg: Double) -> String {
        let months = treeMonths(kg: kg)
        return "\(formatted(months)) tree-months"
    }

    static func drivingMilesAvoidedText(savedKg: Double, vehicle: VehicleEmissionsProfile? = nil) -> String {
        let miles = drivingMilesAvoided(savedKg: savedKg, vehicle: vehicle)
        return "\(formatted(miles)) miles of driving avoided"
    }

    /// kg CO₂ formatted to 1–2 decimals, e.g. "4.7 kg" — the app never surfaces raw grams.
    static func kgText(_ kg: Double) -> String {
        "\(formatted(kg)) kg CO₂"
    }

    private static func formatted(_ value: Double) -> String {
        let decimals = value < 10 ? 2 : 1
        return String(format: "%.\(decimals)f", value)
    }
}
