import SwiftUI
import SwiftData
import VisionKit

struct GarageView: View {
    @Query(sort: \Vehicle.createdAt, order: .reverse) private var vehicles: [Vehicle]
    @Environment(\.modelContext) private var modelContext
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            Group {
                if vehicles.isEmpty {
                    ContentUnavailableView(
                        "No vehicles yet",
                        systemImage: "car",
                        description: Text("Add a US-market car to use EPA-specific CO₂ rates. Until then, driving uses a flat average.")
                    )
                } else {
                    List {
                        ForEach(vehicles) { vehicle in
                            VehicleRow(vehicle: vehicle) {
                                setActive(vehicle)
                            }
                        }
                        .onDelete(perform: delete)
                    }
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

private struct VehicleRow: View {
    let vehicle: Vehicle
    let onActivate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(vehicle.displayName)
                    .font(.headline)
                Spacer()
                if vehicle.isActive {
                    Text("Active")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.accentColor.opacity(0.15))
                        .clipShape(Capsule())
                }
            }
            Text(vehicle.trim)
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                if vehicle.isElectric {
                    Label("EV · grid estimate", systemImage: "bolt.fill")
                } else {
                    Text("\(Int(vehicle.co2TailpipeGpm.rounded())) g/mi tailpipe")
                }
                Text(vehicle.hasEPATestedCO2 ? "EPA-tested" : "Estimated factor")
                    .foregroundStyle(.secondary)
            }
            .font(.caption2)

            if !vehicle.isActive {
                Button("Set active", action: onActivate)
                    .font(.caption.weight(.semibold))
            }
        }
        .padding(.vertical, 4)
    }
}
