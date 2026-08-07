import SwiftUI
import SwiftData

struct TripHistoryView: View {
    @Query(sort: \Trip.date, order: .reverse) private var trips: [Trip]
    @Query(sort: \Vehicle.createdAt, order: .reverse) private var vehicles: [Vehicle]
    @Environment(\.modelContext) private var modelContext

    @State private var modeFilter: TransportMode?
    @State private var vehicleFilterID: PersistentIdentifier?
    @State private var filterToUnassigned: Bool
    @State private var showingLog = false

    /// `filterToUnassigned` backs the Garage tab's "Unassigned Trips" card — trips with no
    /// assigned vehicle (walking, transit, driving without a car on file).
    init(initialVehicleFilter: Vehicle? = nil, filterToUnassigned: Bool = false) {
        _vehicleFilterID = State(initialValue: initialVehicleFilter?.persistentModelID)
        _filterToUnassigned = State(initialValue: filterToUnassigned)
    }

    private var filtered: [Trip] {
        trips.filter { trip in
            if let modeFilter, trip.mode != modeFilter { return false }
            if filterToUnassigned { return trip.vehicle == nil }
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
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        delete(trip)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                    .accessibilityIdentifier("deleteTripSwipeButton")
                                }
                        }
                        .onDelete(perform: delete)
                    }
                }
            }
            .navigationTitle(navigationTitle)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !filtered.isEmpty {
                        EditButton()
                    }
                }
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

            if !vehicles.isEmpty && !filterToUnassigned {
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
        if filterToUnassigned { return "Unassigned Trips" }
        if let vehicleFilterID, let vehicle = vehicles.first(where: { $0.persistentModelID == vehicleFilterID }) {
            return vehicle.displayName
        }
        return "Trips"
    }

    private func delete(_ trip: Trip) {
        modelContext.delete(trip)
        try? modelContext.save()
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            delete(filtered[index])
        }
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
