import SwiftUI
import SwiftData
import VisionKit

struct VehicleSelectionView: View {
    @StateObject private var viewModel = VehicleViewModel()
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var showingScanner = false
    @State private var saveError: String?

    var body: some View {
        Form {
            Section("VIN (optional)") {
                TextField("17-character VIN", text: $viewModel.vinText)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("vinField")

                HStack {
                    Button("Decode VIN") {
                        Task { await viewModel.decodeVIN() }
                    }
                    .disabled(viewModel.vinText.isEmpty || viewModel.isLoading)

                    if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
                        Button("Scan VIN") {
                            showingScanner = true
                        }
                    }
                }

                Text("US-market VINs only. Emissions still come from FuelEconomy.gov after you confirm the trim.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Select vehicle") {
                pickerRow(title: "Year", selection: viewModel.selectedYear, items: viewModel.years) { year in
                    Task { await viewModel.selectYear(year) }
                }
                pickerRow(title: "Make", selection: viewModel.selectedMake, items: viewModel.makes) { make in
                    Task { await viewModel.selectMake(make) }
                }
                .disabled(viewModel.selectedYear == nil)
                pickerRow(title: "Model", selection: viewModel.selectedModel, items: viewModel.models) { model in
                    Task { await viewModel.selectModel(model) }
                }
                .disabled(viewModel.selectedMake == nil)

                if !viewModel.options.isEmpty {
                    Picker("Trim / option", selection: Binding(
                        get: { viewModel.selectedOptionId ?? "" },
                        set: { id in Task { await viewModel.selectOption(id) } }
                    )) {
                        Text("Select…").tag("")
                        ForEach(viewModel.options) { option in
                            Text(option.text).tag(option.value)
                        }
                    }
                }
            }

            if let detail = viewModel.previewDetail {
                Section("EPA record") {
                    LabeledContent("Vehicle", value: "\(detail.year) \(detail.make) \(detail.model)")
                    LabeledContent("Fuel", value: detail.fuelType1 ?? "—")
                    if detail.isElectric {
                        LabeledContent("Tailpipe", value: "0 g/mi (EV)")
                        if let combE = detail.combEValue {
                            LabeledContent("Efficiency", value: String(format: "%.1f kWh/100 mi", combE))
                        }
                        Text("Trips will use estimated grid emissions (348 g CO₂/kWh U.S. average), not tailpipe alone.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        LabeledContent("Tailpipe CO₂", value: String(format: "%.0f g/mi", detail.co2Gpm))
                        LabeledContent(
                            "Data",
                            value: detail.yearInt >= 2013 ? "EPA-tested" : "Estimated from emission factor"
                        )
                    }
                }
            }

            if viewModel.isLoading {
                Section {
                    ProgressView("Loading…")
                }
            }

            if let info = viewModel.infoMessage {
                Section {
                    Text(info).font(.footnote)
                }
            }

            if let error = viewModel.errorMessage ?? saveError {
                Section {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationTitle("Add vehicle")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    do {
                        _ = try viewModel.saveVehicle(into: modelContext, makeActive: true)
                        dismiss()
                    } catch {
                        saveError = error.localizedDescription
                    }
                }
                .disabled(viewModel.previewDetail == nil)
                .accessibilityIdentifier("saveVehicleButton")
            }
        }
        .task {
            await viewModel.loadYears()
        }
        .sheet(isPresented: $showingScanner) {
            VINScannerView { code in
                viewModel.vinText = code
                showingScanner = false
                Task { await viewModel.decodeVIN() }
            }
        }
    }

    @ViewBuilder
    private func pickerRow(
        title: String,
        selection: String?,
        items: [FuelEconomyMenuItem],
        onSelect: @escaping (String) -> Void
    ) -> some View {
        Picker(title, selection: Binding(
            get: { selection ?? "" },
            set: { value in
                guard !value.isEmpty else { return }
                onSelect(value)
            }
        )) {
            Text("Select…").tag("")
            ForEach(items) { item in
                Text(item.text).tag(item.value)
            }
        }
    }
}

struct VINScannerView: UIViewControllerRepresentable {
    var onScan: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.code39, .code128, .qr, .pdf417, .dataMatrix])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ uiViewController: DataScannerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onScan: onScan)
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onScan: (String) -> Void
        init(onScan: @escaping (String) -> Void) { self.onScan = onScan }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            if case .barcode(let barcode) = item, let payload = barcode.payloadStringValue {
                let cleaned = VINValidator.normalize(payload)
                if case .success(let vin) = VINValidator.validate(cleaned) {
                    onScan(vin)
                } else if cleaned.count >= 17 {
                    onScan(String(cleaned.prefix(17)))
                }
            }
        }
    }
}
