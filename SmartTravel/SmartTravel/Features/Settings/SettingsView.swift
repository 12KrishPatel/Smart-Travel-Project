import SwiftUI

/// Presented from the Map tab's avatar button. Owns the one cross-feature preference the redesign
/// introduces: the daily CO₂ target that drives the Emissions streak and daily-footprint chart.
struct SettingsView: View {
    @AppStorage("dailyTargetKg") private var dailyTargetKg: Double = 3.0
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(value: $dailyTargetKg, in: 0.5...20, step: 0.5) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Daily CO₂ target")
                            Text(String(format: "%.1f kg / day", dailyTargetKg))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("dailyTargetStepper")
                } header: {
                    Text("Low-carbon streak")
                } footer: {
                    Text("A day counts toward your streak when your logged trips emit less than this target.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
