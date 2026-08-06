import SwiftData
import SwiftUI

struct SavingsView: View {
    @StateObject private var viewModel: SavingsViewModel
    @Binding var incomingDistanceKilometers: Double?
    @Query(filter: #Predicate<Vehicle> { $0.isActive }) private var activeVehicles: [Vehicle]

    init(incomingDistanceKilometers: Binding<Double?>) {
        _incomingDistanceKilometers = incomingDistanceKilometers
        let initial = incomingDistanceKilometers.wrappedValue
        _viewModel = StateObject(wrappedValue: SavingsViewModel(distanceKilometers: initial))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Compare CO₂ across travel modes for the same trip distance.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if let vehicle = activeVehicles.first {
                        Text("Active vehicle: \(vehicle.displayName) — driving uses EPA rates.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("No active vehicle — driving uses the flat 192 g/km average.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Distance (km)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        TextField("e.g. 12.5", text: $viewModel.distanceKilometersText)
                            .keyboardType(.decimalPad)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("distanceField")
                    }

                    Picker("Your mode", selection: $viewModel.mode) {
                        ForEach(TransportMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: viewModel.mode) { _, _ in
                        viewModel.recalculate()
                    }

                    Button("Calculate") {
                        viewModel.recalculate()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.15, green: 0.52, blue: 0.38))
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("calculateSavingsButton")

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }

                    if let absolute = viewModel.absoluteEmissionsGrams {
                        Text("Your trip: \(Int(absolute.rounded())) g CO₂ (\(viewModel.mode.displayName))")
                            .font(.subheadline.weight(.medium))
                        if let label = viewModel.emissionsKindLabel {
                            Text(label)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if !viewModel.rows.isEmpty {
                        Text("CO₂ waste vs other modes")
                            .font(.headline)

                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(viewModel.rows) { row in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(row.mode.displayName)
                                            .font(.subheadline.weight(.semibold))
                                        Spacer()
                                        Text("\(Int(row.gramsWasted.rounded())) g wasted")
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    }
                                    GeometryReader { geo in
                                        let fraction = viewModel.maxWasted > 0
                                            ? row.gramsWasted / viewModel.maxWasted
                                            : 0
                                        RoundedRectangle(cornerRadius: 6)
                                            .fill(Color(red: 0.15, green: 0.52, blue: 0.38).opacity(0.15))
                                            .overlay(alignment: .leading) {
                                                RoundedRectangle(cornerRadius: 6)
                                                    .fill(barColor(for: row.mode))
                                                    .frame(width: max(4, geo.size.width * fraction))
                                            }
                                    }
                                    .frame(height: 14)
                                }
                            }
                        }
                        .padding()
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }

                    ratesFooter
                }
                .padding()
            }
            .navigationTitle("CO₂ Savings")
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.94, green: 0.97, blue: 0.94),
                        Color(red: 0.90, green: 0.94, blue: 0.98)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            )
            .onChange(of: incomingDistanceKilometers) { _, newValue in
                if let km = newValue {
                    viewModel.applyRouteDistance(km)
                }
            }
            .onAppear {
                viewModel.updateVehicle(activeVehicles.first?.emissionsProfile)
                if let km = incomingDistanceKilometers {
                    viewModel.applyRouteDistance(km)
                }
            }
            .onChange(of: activeVehicles.first?.fuelEconomyId) { _, _ in
                viewModel.updateVehicle(activeVehicles.first?.emissionsProfile)
            }
        }
    }

    private var ratesFooter: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Emission rates")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            if let vehicle = activeVehicles.first {
                let gPerKm = EmissionsCalculator.drivingGramsPerKilometer(vehicle: vehicle.emissionsProfile)
                Text("Driving (your car): \(Int(gPerKm.rounded())) g/km")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text("Driving (average): 192 g/km")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            ForEach(TransportMode.allCases.filter { $0 != .driving }) { mode in
                Text("\(mode.displayName): \(Int(mode.emissionRateGramsPerKm)) g/km")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 8)
    }

    private func barColor(for mode: TransportMode) -> Color {
        switch mode {
        case .driving: return Color(red: 0.75, green: 0.28, blue: 0.22)
        case .transit: return Color(red: 0.85, green: 0.55, blue: 0.15)
        case .walking: return Color(red: 0.15, green: 0.52, blue: 0.38)
        }
    }
}
