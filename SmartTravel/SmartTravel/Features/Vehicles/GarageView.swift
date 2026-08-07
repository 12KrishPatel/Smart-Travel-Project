import SwiftUI
import SwiftData
import VisionKit

struct GarageView: View {
    @Query(sort: \Vehicle.createdAt, order: .reverse) private var vehicles: [Vehicle]
    @Query private var trips: [Trip]
    @Environment(\.modelContext) private var modelContext
    @State private var showingAdd = false

    private var unassignedTrips: [Trip] {
        trips.filter { $0.vehicle == nil }
    }

    private func trips(for vehicle: Vehicle) -> [Trip] {
        trips.filter { $0.vehicle?.persistentModelID == vehicle.persistentModelID }
    }

    var body: some View {
        NavigationStack {
            Group {
                if vehicles.isEmpty && unassignedTrips.isEmpty {
                    ContentUnavailableView(
                        "No vehicles yet",
                        systemImage: "car",
                        description: Text("Add a US-market car to use EPA-specific CO₂ rates. Until then, driving uses a flat average.")
                    )
                } else {
                    List {
                        ForEach(vehicles) { vehicle in
                            VehicleCardView(
                                vehicle: vehicle,
                                trips: trips(for: vehicle),
                                isActive: vehicle.isActive,
                                onActivate: { setActive(vehicle) }
                            )
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                        }
                        .onDelete(perform: delete)

                        if !unassignedTrips.isEmpty {
                            NoVehicleCardView(trips: unassignedTrips)
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                        }

                        addVehicleTile
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 16, trailing: 16))
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Garage")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityIdentifier("addVehicleButton")
                }
            }
            .sheet(isPresented: $showingAdd) {
                NavigationStack {
                    VehicleSelectionView()
                }
            }
        }
    }

    private var addVehicleTile: some View {
        Button {
            showingAdd = true
        } label: {
            HStack {
                Image(systemName: "plus.circle")
                Text("Add a vehicle")
                    .font(.subheadline.weight(.semibold))
                Spacer()
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .foregroundStyle(.secondary)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                    .foregroundStyle(.secondary.opacity(0.5))
            )
        }
        .accessibilityIdentifier("addVehicleTile")
    }

    private func setActive(_ vehicle: Vehicle) {
        for item in vehicles { item.isActive = false }
        vehicle.isActive = true
        try? modelContext.save()
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(vehicles[index])
        }
        try? modelContext.save()
    }
}

// MARK: - Vehicle card

private struct VehicleCardView: View {
    let vehicle: Vehicle
    let trips: [Trip]
    let isActive: Bool
    let onActivate: () -> Void

    @State private var expanded = false

    private var recentTrips: [Trip] { Array(trips.sorted { $0.date > $1.date }.prefix(3)) }
    private var totalKm: Double { trips.reduce(0) { $0 + $1.distanceKilometers } }
    private var totalKg: Double { trips.reduce(0) { $0 + $1.co2Kilograms } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider().padding(.horizontal, 16)
            statRow

            if expanded {
                Divider().padding(.horizontal, 16)
                expandedContent
            } else {
                collapsedFooter
            }
        }
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(isActive ? Color.accentColor : Color.clear, lineWidth: 1.5)
        )
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.accentColor.opacity(0.12))
                Image(systemName: vehicle.isElectric ? "bolt.car.fill" : "car.fill")
                    .foregroundStyle(Color.accentColor)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 4) {
                Text(vehicle.displayName)
                    .font(.headline)
                Text(vehicle.trim.isEmpty ? "Base trim" : vehicle.trim)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                badges
            }

            Spacer(minLength: 8)

            if isActive {
                Text("ACTIVE")
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.accentColor.opacity(0.15))
                    .foregroundStyle(Color.accentColor)
                    .clipShape(Capsule())
            } else {
                Button("Set active", action: onActivate)
                    .font(.caption.weight(.semibold))
            }
        }
        .padding(16)
    }

    private var badges: some View {
        HStack(spacing: 6) {
            if vehicle.isElectric && vehicle.emissionsProfile.usesGridEstimate {
                badge("Grid estimate")
            } else {
                badge(vehicle.hasEPATestedCO2 ? "EPA-tested" : "Estimated factor")
            }
            badge(rateText)
        }
        .padding(.top, 2)
    }

    private var rateText: String {
        if vehicle.isElectric, let kWh = vehicle.kWhPer100Miles, vehicle.emissionsProfile.usesGridEstimate {
            return String(format: "%.1f kWh/100mi", kWh)
        }
        return "\(Int(vehicle.co2TailpipeGpm.rounded())) g/mi"
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.secondary.opacity(0.12))
            .clipShape(Capsule())
    }

    private var statRow: some View {
        HStack {
            statItem(value: "\(trips.count)", label: "Trips")
            Spacer()
            statItem(value: String(format: "%.0f km", totalKm), label: "Driven")
            Spacer()
            statItem(value: RelatableUnits.kgText(totalKg), label: "CO₂")
        }
        .padding(16)
    }

    private func statItem(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.subheadline.weight(.semibold))
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var collapsedFooter: some View {
        Button {
            withAnimation { expanded = true }
        } label: {
            HStack {
                Text(trips.isEmpty ? "No trips yet" : "\(trips.count) trip\(trips.count == 1 ? "" : "s") logged")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var expandedContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            if recentTrips.isEmpty {
                Text("No trips yet")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(recentTrips) { trip in
                    TripSummaryRow(trip: trip)
                }
            }

            if !trips.isEmpty {
                NavigationLink {
                    TripHistoryView(initialVehicleFilter: vehicle)
                } label: {
                    HStack {
                        Text("See all \(trips.count) trips")
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                    }
                }
                .foregroundStyle(Color.accentColor)
            }

            Button {
                withAnimation { expanded = false }
            } label: {
                HStack {
                    Spacer()
                    Image(systemName: "chevron.up")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
            }
            .buttonStyle(.plain)
        }
        .padding(16)
    }
}

// MARK: - No vehicle card

private struct NoVehicleCardView: View {
    let trips: [Trip]

    @State private var expanded = false

    private var recentTrips: [Trip] { Array(trips.sorted { $0.date > $1.date }.prefix(3)) }
    private var totalKm: Double { trips.reduce(0) { $0 + $1.distanceKilometers } }
    private var totalKg: Double { trips.reduce(0) { $0 + $1.co2Kilograms } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider().padding(.horizontal, 16)
            statRow

            if expanded {
                Divider().padding(.horizontal, 16)
                expandedContent
            } else {
                collapsedFooter
            }
        }
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.secondary.opacity(0.12))
                Image(systemName: "figure.walk")
                    .foregroundStyle(.secondary)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text("No vehicle")
                    .font(.headline)
                Text("Walking, transit & unassigned driving")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(16)
    }

    private var statRow: some View {
        HStack {
            statItem(value: "\(trips.count)", label: "Trips")
            Spacer()
            statItem(value: String(format: "%.0f km", totalKm), label: "Traveled")
            Spacer()
            statItem(value: RelatableUnits.kgText(totalKg), label: "CO₂")
        }
        .padding(16)
    }

    private func statItem(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.subheadline.weight(.semibold))
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var collapsedFooter: some View {
        Button {
            withAnimation { expanded = true }
        } label: {
            HStack {
                Text(trips.isEmpty ? "No trips yet" : "\(trips.count) trip\(trips.count == 1 ? "" : "s") logged")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var expandedContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            if recentTrips.isEmpty {
                Text("No trips yet")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(recentTrips) { trip in
                    TripSummaryRow(trip: trip)
                }
            }

            if !trips.isEmpty {
                NavigationLink {
                    TripHistoryView(filterToNoVehicle: true)
                } label: {
                    HStack {
                        Text("See all \(trips.count) trips")
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                    }
                }
                .foregroundStyle(Color.accentColor)
            }

            Button {
                withAnimation { expanded = false }
            } label: {
                HStack {
                    Spacer()
                    Image(systemName: "chevron.up")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
            }
            .buttonStyle(.plain)
        }
        .padding(16)
    }
}

// MARK: - Shared trip row

private struct TripSummaryRow: View {
    let trip: Trip

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(routeText)
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                Text(trip.date, style: .date)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(String(format: "%.1f km", trip.distanceKilometers))
                    .font(.caption2)
                Text(RelatableUnits.kgText(trip.co2Kilograms))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var routeText: String {
        if let origin = trip.originName, let destination = trip.destinationName {
            return "\(origin) → \(destination)"
        }
        return "\(trip.mode.displayName) trip"
    }
}
