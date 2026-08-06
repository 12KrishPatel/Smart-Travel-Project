import Foundation
import SwiftData

@MainActor
final class VehicleViewModel: ObservableObject {
    @Published var years: [FuelEconomyMenuItem] = []
    @Published var makes: [FuelEconomyMenuItem] = []
    @Published var models: [FuelEconomyMenuItem] = []
    @Published var options: [FuelEconomyMenuItem] = []

    @Published var selectedYear: String?
    @Published var selectedMake: String?
    @Published var selectedModel: String?
    @Published var selectedOptionId: String?

    @Published var vinText = ""
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var previewDetail: FuelEconomyVehicleDetail?
    @Published var infoMessage: String?

    private let fuelEconomy: FuelEconomyClient
    private let vpic: VPICClient

    init(
        fuelEconomy: FuelEconomyClient = .shared,
        vpic: VPICClient = .shared
    ) {
        self.fuelEconomy = fuelEconomy
        self.vpic = vpic
    }

    func loadYears() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            years = try await fuelEconomy.years()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func selectYear(_ year: String) async {
        selectedYear = year
        selectedMake = nil
        selectedModel = nil
        selectedOptionId = nil
        previewDetail = nil
        makes = []
        models = []
        options = []
        isLoading = true
        defer { isLoading = false }
        do {
            makes = try await fuelEconomy.makes(year: year)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func selectMake(_ make: String) async {
        selectedMake = make
        selectedModel = nil
        selectedOptionId = nil
        previewDetail = nil
        models = []
        options = []
        guard let year = selectedYear else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            models = try await fuelEconomy.models(year: year, make: make)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func selectModel(_ model: String) async {
        selectedModel = model
        selectedOptionId = nil
        previewDetail = nil
        options = []
        guard let year = selectedYear, let make = selectedMake else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            options = try await fuelEconomy.options(year: year, make: make, model: model)
            if options.count == 1, let only = options.first {
                await selectOption(only.value)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func selectOption(_ id: String) async {
        selectedOptionId = id
        isLoading = true
        defer { isLoading = false }
        do {
            previewDetail = try await fuelEconomy.vehicle(id: id)
            errorMessage = nil
        } catch {
            previewDetail = nil
            errorMessage = error.localizedDescription
        }
    }

    func decodeVIN() async {
        errorMessage = nil
        infoMessage = nil
        isLoading = true
        defer { isLoading = false }
        do {
            let decoded = try await vpic.decode(vin: vinText)
            await applyDecodedVIN(decoded)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func applyDecodedVIN(_ decoded: VPICDecodeResult) async {
        infoMessage = "VIN matched \(decoded.year) \(decoded.make) \(decoded.model). Confirm the trim below."
        await loadYears()
        await selectYear(decoded.year)

        // Match make case-insensitively
        if let makeItem = makes.first(where: { $0.value.caseInsensitiveCompare(decoded.make) == .orderedSame }) {
            await selectMake(makeItem.value)
        } else {
            errorMessage = "Vehicle not found in FuelEconomy.gov. Enter year, make, and model manually. (US-market only.)"
            return
        }

        // Prefer exact model match; otherwise try prefix match (e.g. "Model 3" vs "Model 3 RWD")
        if let modelItem = models.first(where: { $0.value.caseInsensitiveCompare(decoded.model) == .orderedSame }) {
            await selectModel(modelItem.value)
        } else if let modelItem = models.first(where: {
            $0.value.localizedCaseInsensitiveContains(decoded.model)
                || decoded.model.localizedCaseInsensitiveContains($0.value)
        }) {
            await selectModel(modelItem.value)
        } else {
            errorMessage = "Model “\(decoded.model)” not listed. Pick the closest model manually."
        }
    }

    func saveVehicle(into context: ModelContext, makeActive: Bool = true) throws -> Vehicle {
        guard let detail = previewDetail else {
            throw FuelEconomyError.decodingFailed
        }

        if makeActive {
            let descriptor = FetchDescriptor<Vehicle>()
            let existing = try context.fetch(descriptor)
            for vehicle in existing { vehicle.isActive = false }
        }

        let vehicle = Vehicle(
            fuelEconomyId: detail.fuelEconomyId,
            year: detail.yearInt,
            make: detail.make,
            model: detail.model,
            trim: detail.trimLabel,
            co2TailpipeGpm: detail.co2Gpm,
            mpgCity: detail.mpgCityValue,
            mpgHighway: detail.mpgHighwayValue,
            mpgComb: detail.mpgCombValue,
            fuelType: detail.fuelType1 ?? "",
            isElectric: detail.isElectric,
            isPHEV: detail.isPHEV,
            kWhPer100Miles: detail.combEValue,
            isActive: makeActive,
            vin: {
                if case .success(let vin) = VINValidator.validate(vinText) { return vin }
                return nil
            }()
        )

        context.insert(vehicle)
        try context.save()
        return vehicle
    }
}
