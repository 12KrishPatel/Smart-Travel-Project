import SwiftUI
import SwiftData

struct TripHistoryView: View {
    @Query(sort: \Trip.date, order: .reverse) private var trips: [Trip]
    @Query(sort: \Vehicle.createdAt, order: .reverse) private var vehicles: [Vehicle]
    @Environment(\.modelContext) private var modelContext

    @State private var modeFilter: TransportMode?
    @State private var vehicleFilterID: PersistentIdentifier?
    @State private var filterToNoVehicle: Bool
    @State private var showingLog = false

    /// `filterToNoVehicle` backs the Garage tab's "No vehicle" card — trips with no assigned
    /// vehicle (walking, transit, driving without a car on file).
    init(initialVehicleFilter: Vehicle? = nil, filterToNoVehicle: Bool = false) {
        _vehicleFilterID = State(initialValue: initialVehicleFilter?.persistentModelID)
        _filterToNoVehicle = State(initialValue: filterToNoVehicle)
    }

    private var filtered: [Trip] {
        trips.filter { trip in
            if let modeFilter, trip.mode != modeFilter { return false }
            if filterToNoVehicle { return trip.vehicle == nil }
            if let vehicleFilterID {
                guard let vehicle = trip.vehicle else { return false }
                return vehicle.persistentModelID == vehicleFilterID
            }
            return true
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                filters
                if filtered.isEmpty {
                    ContentUnavailableView(
                        "No trips yet",
                        systemImage: "list.bullet.rectangle",
                        description: Text("Log a trip from the route planner or manually.")
                    )
                } else {
                    List {
                        ForEach(filtered) { trip in
                            TripRow(trip: trip)
                        }
                        .onDelete(perform: delete)
                    }
                }
            }
            .navigationTitle(navigationTitle)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingLog = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityIdentifier("addTripButton")
                }
            }
            .sheet(isPresented: $showingLog) {
                NavigationStack {
                    LogTripView(source: .manual)
                }
            }
        }
    }

    private var filters: some View {
        VStack(spacing: 8) {
            Picker("Mode", selection: Binding(
                get: { modeFilter.map(\.rawValue) ?? "all" },
                set: { modeFilter = TransportMode(rawValue: $0) }
            )) {
                Text("All modes").tag("all")
                ForEach(TransportMode.allCases) { mode in
                    Text(mode.displayName).tag(mode.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            if !vehicles.isEmpty && !filterToNoVehicle {
                Picker("Vehicle", selection: Binding(
                    get: { vehicleFilterID.map { "\($0.hashValue)" } ?? "all" },
                    set: { raw in
                        if raw == "all" {
                            vehicleFilterID = nil
                        } else {
                            vehicleFilterID = vehicles.first(where: { "\($0.persistentModelID.hashValue)" == raw })?.persistentModelID
                        }
                    }
                )) {
                    Text("All vehicles").tag("all")
                    ForEach(vehicles) { vehicle in
                        Text(vehicle.displayName).tag("\(vehicle.persistentModelID.hashValue)")
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.vertical, 8)
    }

    private var navigationTitle: String {
        if filterToNoVehicle { return "No Vehicle" }
        if let vehicleFilterID, let vehicle = vehicles.first(where: { $0.persistentModelID == vehicleFilterID }) {
            return vehicle.displayName
        }
        return "Trips"
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(filtered[index])
        }
        try? modelContext.save()
    }
}

private struct TripRow: View {
    let trip: Trip

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(trip.mode.displayName)
                    .font(.headline)
                Spacer()
                Text("\(Int(trip.co2Grams.rounded())) g")
                    .font(.subheadline.weight(.semibold))
            }
            Text(trip.date, style: .date)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Text(String(format: "%.1f km", trip.distanceKilometers))
                if let vehicle = trip.vehicle {
                    Text("· \(vehicle.displayName)")
                }
                Text("· \(trip.emissionsKind.displayName)")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
