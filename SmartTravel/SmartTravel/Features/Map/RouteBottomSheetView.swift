import SwiftUI

/// Content of the Map tab's route sheet, presented only once a destination is resolved (see
/// `MapView.routeSheetPresented`). Only items 2–5 (mode chips through the savings comparison)
/// scroll; the destination header and the Go/Log footer stay fixed.
struct RouteBottomSheetView: View {
    @ObservedObject var viewModel: MapViewModel
    @State private var showingVehiclePicker = false
    @State private var showingLogTrip = false

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    modeChips
                    selectedRouteCard
                    if viewModel.selectedMode == .driving {
                        activeVehicleRow
                    }
                    switchingSavesYou
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 8)
            }

            footer
        }
        .sheet(isPresented: $showingVehiclePicker) {
            NavigationStack { VehicleSelectionView() }
        }
        .sheet(isPresented: $showingLogTrip) {
            if let route = viewModel.currentRoute {
                NavigationStack {
                    LogTripView(
                        initialDistanceMeters: route.distanceMeters,
                        initialMode: viewModel.selectedMode,
                        originName: route.origin,
                        destinationName: route.destination,
                        source: .routePlanner
                    )
                }
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.resolvedDestination?.name ?? "Destination")
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                if let route = viewModel.currentRoute {
                    Text("\(distanceAwayText(route)) away")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button {
                viewModel.clearDestination()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.secondary)
            }
            .accessibilityIdentifier("closeRouteButton")
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }

    // MARK: - Mode chips

    private var modeChips: some View {
        HStack(spacing: 10) {
            ForEach(TransportMode.allCases) { mode in
                ModeChipView(
                    mode: mode,
                    isSelected: viewModel.selectedMode == mode,
                    duration: viewModel.routes[mode]?.durationText,
                    kg: viewModel.kgCO2(for: mode)
                )
                .onTapGesture { viewModel.selectMode(mode) }
            }
        }
    }

    // MARK: - Selected route card

    private var selectedRouteCard: some View {
        let mode = viewModel.selectedMode
        let route = viewModel.currentRoute
        let kg = viewModel.kgCO2(for: mode) ?? 0

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: mode.symbolName)
                    .font(.title3)
                    .foregroundStyle(mode.tint)
                    .frame(width: 32, height: 32)
                    .background(mode.tint.opacity(0.12))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(mode.displayName) · \(route?.durationText ?? "—")")
                        .font(.headline)
                    Text(sublineText(route: route))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(kgText(kg))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(mode.tint)
            }

            Divider()

            Text("≈ \(RelatableUnits.treeMonthsText(kg: kg)) to offset (\(RelatableUnits.kgText(kg)))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func sublineText(route: RouteResult?) -> String {
        guard let route else { return "—" }
        let vehicleName = viewModel.selectedMode == .driving
            ? (viewModel.activeVehicle?.displayName ?? "No vehicle")
            : viewModel.selectedMode.displayName
        return "\(distanceAwayText(route)) · \(vehicleName)"
    }

    // MARK: - Active vehicle row

    private var activeVehicleRow: some View {
        HStack {
            Image(systemName: "car.fill")
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 1) {
                Text(viewModel.activeVehicle?.displayName ?? "No vehicle")
                    .font(.subheadline.weight(.medium))
                Text(viewModel.activeVehicle == nil ? "Using flat average rate" : "Active vehicle")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Change") { showingVehiclePicker = true }
                .font(.caption.weight(.semibold))
        }
        .padding(12)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Switching saves you

    private var switchingSavesYou: some View {
        let rows = viewModel.comparisonRows
        let maxWasted = rows.map(\.gramsWasted).max() ?? 1

        return Group {
            if !rows.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("SWITCHING SAVES YOU")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .tracking(0.5)

                    ForEach(rows) { row in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(row.mode.displayName)
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text(kgText(row.gramsWasted / 1000.0) + " wasted")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            GeometryReader { geo in
                                let fraction = maxWasted > 0 ? row.gramsWasted / maxWasted : 0
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(row.mode.tint.opacity(0.15))
                                    .overlay(alignment: .leading) {
                                        RoundedRectangle(cornerRadius: 6)
                                            .fill(row.mode.tint)
                                            .frame(width: max(4, geo.size.width * fraction))
                                    }
                            }
                            .frame(height: 12)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 12) {
            Button {
                viewModel.openInMaps()
            } label: {
                Text("Go")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(viewModel.selectedMode.tint)
            .disabled(!viewModel.hasDestination)
            .accessibilityIdentifier("goButton")

            Button {
                showingLogTrip = true
            } label: {
                Image(systemName: "plus")
                    .font(.headline)
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(.bordered)
            .disabled(!viewModel.hasDestination)
            .accessibilityIdentifier("logTripFromMapButton")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.regularMaterial)
    }

    private func distanceAwayText(_ route: RouteResult) -> String {
        String(format: "%.1f km", route.distanceKilometers)
    }

    private func kgText(_ kg: Double) -> String {
        String(format: kg < 10 ? "%.2f kg" : "%.1f kg", kg)
    }
}

private struct ModeChipView: View {
    let mode: TransportMode
    let isSelected: Bool
    let duration: String?
    let kg: Double?

    var body: some View {
        VStack(spacing: 4) {
            Text(mode.emoji)
                .font(.title3)
            Text(duration ?? "—")
                .font(.caption.weight(.semibold))
            Text(kg.map { String(format: $0 < 10 ? "%.2f kg" : "%.1f kg", $0) } ?? "—")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(mode.tint.opacity(isSelected ? 0.07 : 0.0))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(isSelected ? mode.tint : Color.secondary.opacity(0.2), lineWidth: isSelected ? 1.5 : 1)
        )
        .contentShape(Rectangle())
        .accessibilityIdentifier("modeChip_\(mode.rawValue)")
    }
}
