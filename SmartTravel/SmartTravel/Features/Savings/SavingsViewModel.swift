import Foundation
import SwiftUI

@MainActor
final class SavingsViewModel: ObservableObject {
    @Published var distanceKilometersText: String = ""
    @Published var mode: TransportMode = .driving
    @Published var rows: [EmissionsCalculator.ComparisonRow] = []
    @Published var errorMessage: String?
    @Published var absoluteEmissionsGrams: Double?
    @Published var emissionsKindLabel: String?
    @Published var vehicleProfile: VehicleEmissionsProfile?

    init(distanceKilometers: Double? = nil, mode: TransportMode = .driving) {
        self.mode = mode
        if let distanceKilometers, distanceKilometers > 0 {
            distanceKilometersText = String(format: "%.2f", distanceKilometers)
            recalculate()
        }
    }

    func applyRouteDistance(_ kilometers: Double) {
        guard kilometers > 0 else { return }
        distanceKilometersText = String(format: "%.2f", kilometers)
        recalculate()
    }

    func updateVehicle(_ profile: VehicleEmissionsProfile?) {
        vehicleProfile = profile
        recalculate()
    }

    func recalculate() {
        errorMessage = nil
        rows = []
        absoluteEmissionsGrams = nil
        emissionsKindLabel = nil

        let trimmed = distanceKilometersText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Please enter a distance."
            return
        }

        guard let km = Double(trimmed), km > 0 else {
            errorMessage = EmissionsCalculator.CalculationError.invalidDistance.errorDescription
            return
        }

        do {
            rows = try EmissionsCalculator.compare(
                distanceKilometers: km,
                chosenMode: mode,
                vehicle: vehicleProfile
            )
            let trip = EmissionsCalculator.tripEmissions(
                distanceMeters: km * 1000,
                mode: mode,
                vehicle: mode == .driving ? vehicleProfile : nil
            )
            absoluteEmissionsGrams = trip.grams
            emissionsKindLabel = trip.kind.displayName
        } catch let error as EmissionsCalculator.CalculationError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    var maxWasted: Double {
        rows.map(\.gramsWasted).max() ?? 1
    }
}
