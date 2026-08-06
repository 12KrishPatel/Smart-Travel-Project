import Foundation
import SwiftData

/// Locally cached US EPA/DOE vehicle record from fueleconomy.gov.
/// US-market data only — non-US vehicles are not supported by this data source.
@Model
final class Vehicle {
    var fuelEconomyId: Int
    var year: Int
    var make: String
    var model: String
    var trim: String
    /// Grams of CO₂ per mile (EPA `co2TailpipeGpm`).
    var co2TailpipeGpm: Double
    var mpgCity: Double
    var mpgHighway: Double
    var mpgComb: Double
    var fuelType: String
    var isElectric: Bool
    var isPHEV: Bool
    /// EPA combined electrical efficiency when available (kWh per 100 miles).
    var kWhPer100Miles: Double?
    var isActive: Bool
    var createdAt: Date
    var vin: String?

    @Relationship(deleteRule: .nullify, inverse: \Trip.vehicle)
    var trips: [Trip] = []

    init(
        fuelEconomyId: Int,
        year: Int,
        make: String,
        model: String,
        trim: String,
        co2TailpipeGpm: Double,
        mpgCity: Double,
        mpgHighway: Double,
        mpgComb: Double,
        fuelType: String,
        isElectric: Bool,
        isPHEV: Bool,
        kWhPer100Miles: Double? = nil,
        isActive: Bool = false,
        createdAt: Date = .now,
        vin: String? = nil
    ) {
        self.fuelEconomyId = fuelEconomyId
        self.year = year
        self.make = make
        self.model = model
        self.trim = trim
        self.co2TailpipeGpm = co2TailpipeGpm
        self.mpgCity = mpgCity
        self.mpgHighway = mpgHighway
        self.mpgComb = mpgComb
        self.fuelType = fuelType
        self.isElectric = isElectric
        self.isPHEV = isPHEV
        self.kWhPer100Miles = kWhPer100Miles
        self.isActive = isActive
        self.createdAt = createdAt
        self.vin = vin
    }

    var displayName: String {
        "\(year) \(make) \(model)"
    }

    var trimDisplayName: String {
        trim.isEmpty ? displayName : "\(displayName) — \(trim)"
    }

    /// Model year 2013+ uses EPA-tested tailpipe CO₂; older years are estimated.
    var hasEPATestedCO2: Bool { year >= 2013 }

    var emissionsProfile: VehicleEmissionsProfile {
        VehicleEmissionsProfile(
            co2TailpipeGpm: co2TailpipeGpm,
            isElectric: isElectric,
            isPHEV: isPHEV,
            kWhPer100Miles: kWhPer100Miles,
            year: year
        )
    }
}
