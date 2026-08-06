import Foundation

/// Estimates upstream/grid CO₂ for battery-electric vehicles.
///
/// Default factor: EPA eGRID 2023 U.S. average = 767.2 lb CO₂/MWh ≈ **348 g CO₂/kWh**.
/// Future: substitute a regional eGRID subregion factor when location-based estimates ship.
struct EVEmissionsEstimator: Sendable {
    /// Grams CO₂ per kWh. Override for regional eGRID later.
    static let defaultGramsPerKWh: Double = 348

    let gramsCO2PerKWh: Double

    init(gramsCO2PerKWh: Double = EVEmissionsEstimator.defaultGramsPerKWh) {
        self.gramsCO2PerKWh = gramsCO2PerKWh
    }

    /// - Parameters:
    ///   - miles: Trip distance in miles.
    ///   - kWhPer100Miles: EPA combined electrical consumption.
    func emissionsGrams(miles: Double, kWhPer100Miles: Double) -> Double {
        guard miles > 0, kWhPer100Miles > 0 else { return 0 }
        let kWh = (kWhPer100Miles / 100.0) * miles
        return kWh * gramsCO2PerKWh
    }
}
