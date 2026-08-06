import XCTest
@testable import SmartTravel

final class EmissionsCalculatorTests: XCTestCase {
    func testEmissionRates() {
        XCTAssertEqual(TransportMode.driving.emissionRateGramsPerKm, 192)
        XCTAssertEqual(TransportMode.transit.emissionRateGramsPerKm, 105)
        XCTAssertEqual(TransportMode.walking.emissionRateGramsPerKm, 0)
    }

    func testCompareDrivingShowsWasteVersusGreenerModes() throws {
        let rows = try EmissionsCalculator.compare(distanceKilometers: 10, chosenMode: .driving)
        XCTAssertEqual(rows.count, 2)

        let byMode = Dictionary(uniqueKeysWithValues: rows.map { ($0.mode, $0.gramsWasted) })
        // driving 1920g vs transit 1050g => 870 wasted; vs walking 0 => 1920
        XCTAssertEqual(byMode[.transit] ?? -1, 870, accuracy: 0.001)
        XCTAssertEqual(byMode[.walking] ?? -1, 1920, accuracy: 0.001)
    }

    func testCompareWalkingShowsZeroWaste() throws {
        let rows = try EmissionsCalculator.compare(distanceKilometers: 5, chosenMode: .walking)
        XCTAssertTrue(rows.allSatisfy { $0.gramsWasted == 0 })
    }

    func testMetersToKilometersConversionUsedByRoute() {
        let meters: Double = 16_093.4
        let km = meters / 1000.0
        let grams = EmissionsCalculator.emissionsGrams(distanceKilometers: km, mode: .driving)
        XCTAssertEqual(grams, km * 192, accuracy: 0.01)
    }

    func testInvalidDistanceThrows() {
        XCTAssertThrowsError(try EmissionsCalculator.compare(distanceKilometers: 0, chosenMode: .driving)) { error in
            XCTAssertEqual(error as? EmissionsCalculator.CalculationError, .invalidDistance)
        }
        XCTAssertThrowsError(try EmissionsCalculator.compare(distanceKilometers: -1, chosenMode: .driving))
    }

    func testDistanceTooLargeThrows() {
        XCTAssertThrowsError(
            try EmissionsCalculator.compare(distanceKilometers: 50_001, chosenMode: .driving)
        ) { error in
            XCTAssertEqual(error as? EmissionsCalculator.CalculationError, .distanceTooLarge)
        }
    }

    func testCyclingModeRemoved() {
        XCTAssertFalse(TransportMode.allCases.map(\.rawValue).contains("bicycling"))
        XCTAssertEqual(TransportMode.allCases.count, 3)
    }
}
