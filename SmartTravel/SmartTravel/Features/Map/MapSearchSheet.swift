import CoreLocation
import MapKit
import SwiftUI

/// Destination search sheet presented by the floating search bar. Reuses the completion-row
/// styling from the old route planner; selection now resolves through MapKit's own
/// `MKLocalSearch(completion:)` (see `MapViewModel.selectCompletion(_:originCoordinate:)`) instead
/// of re-encoding text, so category suggestions ("Coffee", "Search Nearby") drill into their own
/// resolved nearby places rather than silently picking one.
struct MapSearchSheet: View {
    @ObservedObject var viewModel: MapViewModel
    let originCoordinate: CLLocationCoordinate2D
    @Environment(\.dismiss) private var dismiss
    @FocusState private var fieldFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchField

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .padding(.horizontal)
                        .padding(.top, 8)
                }

                if !viewModel.nearbyResults.isEmpty {
                    nearbyResultsList
                } else {
                    completionsList
                }

                Spacer(minLength: 0)
            }
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear { fieldFocused = true }
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search for a destination", text: Binding(
                get: { viewModel.destinationText },
                set: { viewModel.onDestinationQueryChanged($0) }
            ))
            .focused($fieldFocused)
            .autocorrectionDisabled()
            .accessibilityIdentifier("mapDestinationField")
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(.thickMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding()
    }

    private var completionsList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(viewModel.completions.prefix(10).enumerated()), id: \.offset) { _, completion in
                    Button {
                        Task {
                            await viewModel.selectCompletion(completion, originCoordinate: originCoordinate)
                            if viewModel.hasDestination {
                                dismiss()
                            }
                        }
                    } label: {
                        completionRow(title: completion.title, subtitle: completion.subtitle)
                    }
                    Divider().padding(.leading, 16)
                }
            }
        }
    }

    private var nearbyResultsList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("NEARBY")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 6)

                ForEach(Array(viewModel.nearbyResults.enumerated()), id: \.offset) { _, item in
                    Button {
                        Task {
                            await viewModel.selectNearbyResult(item, originCoordinate: originCoordinate)
                            dismiss()
                        }
                    } label: {
                        completionRow(
                            title: item.name ?? "Unknown place",
                            subtitle: item.placemark.title ?? ""
                        )
                    }
                    Divider().padding(.leading, 16)
                }
            }
        }
    }

    private func completionRow(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 10)
        .padding(.horizontal, 16)
        .contentShape(Rectangle())
    }
}
