import SwiftUI
import SwiftData

struct LogTripView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Vehicle.createdAt, order: .reverse) private var vehicles: [Vehicle]

    @State private var distanceKilometersText = ""
    @State private var mode: TransportMode = .driving
    @State private var selectedVehicleID: PersistentIdentifier?
    @State private var date = Date()
    @State private var errorMessage: String?
    @State private var previewGrams: Double?
    @State private var previewKind: EmissionsKind = .flatAverage

    var initialDistanceMeters: Double?
    var initialMode: TransportMode
    var originName: String?
    var destinationName: String?
    var source: TripSource

    init(
        initialDistanceMeters: Double? = nil,
        initialMode: TransportMode = .driving,
        originName: String? = nil,
        destinationName: String? = nil,
        source: TripSource = .manual
    ) {
        self.initialDistanceMeters = initialDistanceMeters
        self.initialMode = initialMode
        self.originName = originName
        self.destinationName = destinationName
        self.source = source
        _mode = State(initialValue: initialMode)
        if let meters = initialDistanceMeters {
            _distanceKilometersText = State(initialValue: String(format: "%.2f", meters / 1000.0))
        }
    }

    private var activeVehicle: Vehicle? {
        vehicles.first(where: { $0.isActive })
    }

    private var selectedVehicle: Vehicle? {
        if let id = selectedVehicleID {
            return vehicles.first(where: { $0.persistentModelID == id })
        }
        return mode == .driving ? activeVehicle : nil
    }

    var body: some View {
        Form {
            Section("Trip") {
                DatePicker("Date", selection: $date, displayedComponents: [.date, .hourAndMinute])
                TextField("Distance (km)", text: $distanceKilometersText)
                    .keyboardType(.decimalPad)
                    .accessibilityIdentifier("logTripDistanceField")
                Picker("Mode", selection: $mode) {
                    ForEach(TransportMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .onChange(of: mode) { _, _ in refreshPreview() }
            }

            if mode == .driving {
                Section("Vehicle") {
                    Picker("Car", selection: Binding(
                        get: { selectedVehicleID.map { "\($0.hashValue)" } ?? "none" },
                        set: { raw in
                            if raw == "none" {
                                selectedVehicleID = nil
                            } else if let match = vehicles.first(where: { "\($0.persistentModelID.hashValue)" == raw }) {
                                selectedVehicleID = match.persistentModelID
                            }
                            refreshPreview()
                        }
                    )) {
                        Text("None (flat average)").tag("none")
                        ForEach(vehicles) { vehicle in
                            Text(vehicle.trimDisplayName + (vehicle.isActive ? " ★" : ""))
                                .tag("\(vehicle.persistentModelID.hashValue)")
                        }
                    }
                    .onAppear {
                        if selectedVehicleID == nil, let active = activeVehicle {
                            selectedVehicleID = active.persistentModelID
                        }
                        refreshPreview()
                    }
                }
            }

            if let grams = previewGrams {
                Section("Emissions") {
                    Text("\(Int(grams.rounded())) g CO₂")
                        .font(.headline)
                    Text(previewKind.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if let errorMessage {
                Section {
                    Text(errorMessage).foregroundStyle(.red).font(.footnote)
                }
            }
        }
        .navigationTitle(source == .routePlanner ? "Log this trip?" : "Log trip")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(source == .routePlanner ? "Skip" : "Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .accessibilityIdentifier("saveTripButton")
            }
        }
        .onChange(of: distanceKilometersText) { _, _ in refreshPreview() }
        .onAppear { refreshPreview() }
    }

    private func refreshPreview() {
        guard let km = Double(distanceKilometersText), km > 0 else {
            previewGrams = nil
            return
        }
        let meters = km * 1000
        let vehicle = mode == .driving ? selectedVehicle?.emissionsProfile : nil
        let result = EmissionsCalculator.tripEmissions(
            distanceMeters: meters,
            mode: mode,
            vehicle: vehicle
        )
        previewGrams = result.grams
        previewKind = result.kind
    }

    private func save() {
        errorMessage = nil
        guard let km = Double(distanceKilometersText), km > 0 else {
            errorMessage = "Enter a valid distance."
            return
        }
        let meters = km * 1000
        let vehicle = mode == .driving ? selectedVehicle : nil
        let result = EmissionsCalculator.tripEmissions(
            distanceMeters: meters,
            mode: mode,
            vehicle: vehicle?.emissionsProfile
        )
        let trip = Trip(
            date: date,
            distanceMeters: meters,
            mode: mode,
            co2Grams: result.grams,
            emissionsKind: result.kind,
            source: source,
            vehicle: vehicle,
            originName: source == .routePlanner ? originName : nil,
            destinationName: source == .routePlanner ? destinationName : nil
        )
        modelContext.insert(trip)
        do {
            try modelContext.save()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
