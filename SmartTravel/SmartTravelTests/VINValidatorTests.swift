import XCTest
@testable import SmartTravel

final class VINValidatorTests: XCTestCase {
    // Well-known valid VIN (Honda Accord example used in NHTSA docs/samples)
    private let validVIN = "1HGCM82633A004352"

    func testValidVINPasses() {
        let result = VINValidator.validate(validVIN)
        guard case .success(let vin) = result else {
            return XCTFail("Expected success")
        }
        XCTAssertEqual(vin, validVIN)
    }

    func testWrongLengthFails() {
        XCTAssertEqual(VINValidator.validate("SHORT"), .failure(.wrongLength))
    }

    func testForbiddenCharactersFail() {
        XCTAssertEqual(VINValidator.validate("1HGCM82633A00435I"), .failure(.invalidCharacters))
    }

    func testBadCheckDigitFails() {
        var chars = Array(validVIN)
        chars[8] = chars[8] == "3" ? "4" : "3"
        let mutated = String(chars)
        XCTAssertEqual(VINValidator.validate(mutated), .failure(.badCheckDigit))
    }
}

final class EmissionsVehicleTests: XCTestCase {
    func testUnitConversions() {
        XCTAssertEqual(UnitConversion.metersToMiles(1609.344), 1.0, accuracy: 0.0001)
        XCTAssertEqual(UnitConversion.gramsPerMileToGramsPerKm(161.0), 161.0 / 1.60934, accuracy: 0.01)
        XCTAssertEqual(
            UnitConversion.gramsPerKmToGramsPerMile(UnitConversion.gramsPerMileToGramsPerKm(100)),
            100,
            accuracy: 0.001
        )
    }

    func testFlatAverageWhenNoVehicle() {
        let meters = 10_000.0 // 10 km
        let result = EmissionsCalculator.tripEmissions(
            distanceMeters: meters,
            mode: .driving,
            vehicle: nil
        )
        XCTAssertEqual(result.kind, .flatAverage)
        XCTAssertEqual(result.grams, 10 * 192, accuracy: 0.01)
    }

    func testVehicleTailpipeOverridesFlatRate() {
        let profile = VehicleEmissionsProfile(
            co2TailpipeGpm: 350,
            isElectric: false,
            isPHEV: false,
            kWhPer100Miles: nil,
            year: 2020
        )
        let miles = 10.0
        let meters = miles * UnitConversion.metersPerMile
        let result = EmissionsCalculator.tripEmissions(
            distanceMeters: meters,
            mode: .driving,
            vehicle: profile
        )
        XCTAssertEqual(result.kind, .tailpipe)
        XCTAssertEqual(result.grams, 3500, accuracy: 0.1)
        // Must differ from flat average
        let flat = EmissionsCalculator.tripEmissions(
            distanceMeters: meters,
            mode: .driving,
            vehicle: nil
        )
        XCTAssertNotEqual(result.grams, flat.grams, accuracy: 0.1)
    }

    func testEVUsesGridEstimate() {
        let profile = VehicleEmissionsProfile(
            co2TailpipeGpm: 0,
            isElectric: true,
            isPHEV: false,
            kWhPer100Miles: 25,
            year: 2023
        )
        let miles = 100.0
        let meters = miles * UnitConversion.metersPerMile
        let result = EmissionsCalculator.tripEmissions(
            distanceMeters: meters,
            mode: .driving,
            vehicle: profile
        )
        // 25 kWh/100mi * 100 mi = 25 kWh * 348 g/kWh = 8700 g
        XCTAssertEqual(result.kind, .estimatedGrid)
        XCTAssertEqual(result.grams, 8700, accuracy: 0.1)
    }

    func testEVEstimatorDefaultFactor() {
        XCTAssertEqual(EVEmissionsEstimator.defaultGramsPerKWh, 348)
        let grams = EVEmissionsEstimator().emissionsGrams(miles: 50, kWhPer100Miles: 30)
        // 15 kWh * 348 = 5220
        XCTAssertEqual(grams, 5220, accuracy: 0.1)
    }

    func testWalkingUnaffectedByVehicle() {
        let profile = VehicleEmissionsProfile(
            co2TailpipeGpm: 400,
            isElectric: false,
            isPHEV: false,
            kWhPer100Miles: nil,
            year: 2018
        )
        let result = EmissionsCalculator.tripEmissions(
            distanceMeters: 5000,
            mode: .walking,
            vehicle: profile
        )
        XCTAssertEqual(result.grams, 0, accuracy: 0.001)
        XCTAssertEqual(result.kind, .flatAverage)
    }
}
