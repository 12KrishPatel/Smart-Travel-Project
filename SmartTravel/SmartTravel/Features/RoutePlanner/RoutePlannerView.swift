import MapKit
import SwiftUI

struct RoutePlannerView: View {
    @StateObject private var viewModel = RoutePlannerViewModel()
    @EnvironmentObject private var locationService: LocationService
    @Binding var savingsDistanceKilometers: Double?
    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var showingLogTrip = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    addressFields
                    modePicker
                    calculateButton
                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .accessibilityIdentifier("routeError")
                    }
                    mapSection
                    if let route = viewModel.route {
                        summaryCard(route)
                    }
                }
                .padding()
            }
            .navigationTitle("Smart Travel")
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.93, green: 0.96, blue: 0.98),
                        Color(red: 0.88, green: 0.93, blue: 0.90)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .onAppear {
                locationService.requestPermissionIfNeeded()
                cameraPosition = .region(
                    MKCoordinateRegion(
                        center: locationService.coordinate,
                        span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
                    )
                )
            }
            .onChange(of: viewModel.route) { _, newRoute in
                if let route = newRoute, let region = region(for: route.coordinates) {
                    cameraPosition = .region(region)
                }
            }
            .sheet(isPresented: $showingLogTrip) {
                if let route = viewModel.route {
                    NavigationStack {
                        LogTripView(
                            initialDistanceMeters: route.distanceMeters,
                            initialMode: route.mode,
                            source: .routePlanner
                        )
                    }
                }
            }
        }
    }

    private var addressFields: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Origin")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                TextField("Starting address", text: Binding(
                    get: { viewModel.originText },
                    set: { viewModel.onOriginChanged($0) }
                ))
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.words)
                .accessibilityIdentifier("originField")
                .onTapGesture { viewModel.activeField = .origin }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Destination")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                TextField("Where to?", text: Binding(
                    get: { viewModel.destinationText },
                    set: { viewModel.onDestinationChanged($0) }
                ))
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.words)
                .accessibilityIdentifier("destinationField")
                .onTapGesture { viewModel.activeField = .destination }
            }

            if !viewModel.completions.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(viewModel.completions.prefix(6).enumerated()), id: \.offset) { _, completion in
                        Button {
                            viewModel.selectCompletion(completion)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(completion.title)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)
                                if !completion.subtitle.isEmpty {
                                    Text(completion.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 10)
                        }
                        Divider()
                    }
                }
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
    }

    private var modePicker: some View {
        Picker("Mode", selection: $viewModel.mode) {
            ForEach(TransportMode.allCases) { mode in
                Text(mode.displayName).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("modePicker")
    }

    private var calculateButton: some View {
        Button {
            Task { await viewModel.calculateRoute() }
        } label: {
            HStack {
                if viewModel.isLoading {
                    ProgressView()
                        .tint(.white)
                }
                Text(viewModel.isLoading ? "Calculating…" : "Calculate Route")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
        .buttonStyle(.borderedProminent)
        .tint(Color(red: 0.12, green: 0.45, blue: 0.55))
        .disabled(viewModel.isLoading)
        .accessibilityIdentifier("calculateRouteButton")
    }

    @ViewBuilder
    private var mapSection: some View {
        Map(position: $cameraPosition) {
            if let route = viewModel.route {
                if let start = route.coordinates.first {
                    Marker("Origin", coordinate: start)
                        .tint(.green)
                }
                if let end = route.coordinates.last {
                    Marker("Destination", coordinate: end)
                        .tint(.red)
                }
                MapPolyline(coordinates: route.coordinates)
                    .stroke(Color(red: 0.12, green: 0.45, blue: 0.55), lineWidth: 4)
            } else {
                Marker("You", coordinate: locationService.coordinate)
                    .tint(.blue)
            }
        }
        .frame(height: 280)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func summaryCard(_ route: RouteResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Route Summary")
                .font(.headline)
            HStack {
                Label(route.distanceText, systemImage: "ruler")
                Spacer()
                Label(route.durationText, systemImage: "clock")
            }
            .font(.subheadline)

            Text("\(route.origin) → \(route.destination)")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button("View CO₂ Savings") {
                savingsDistanceKilometers = route.distanceKilometers
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("viewSavingsButton")

            Button("Log this trip…") {
                showingLogTrip = true
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.15, green: 0.52, blue: 0.38))
            .accessibilityIdentifier("logTripFromRouteButton")
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func region(for coordinates: [CLLocationCoordinate2D]) -> MKCoordinateRegion? {
        guard !coordinates.isEmpty else { return nil }
        var minLat = coordinates[0].latitude
        var maxLat = coordinates[0].latitude
        var minLon = coordinates[0].longitude
        var maxLon = coordinates[0].longitude
        for c in coordinates {
            minLat = min(minLat, c.latitude)
            maxLat = max(maxLat, c.latitude)
            minLon = min(minLon, c.longitude)
            maxLon = max(maxLon, c.longitude)
        }
        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2,
            longitude: (minLon + maxLon) / 2
        )
        let span = MKCoordinateSpan(
            latitudeDelta: max((maxLat - minLat) * 1.4, 0.02),
            longitudeDelta: max((maxLon - minLon) * 1.4, 0.02)
        )
        return MKCoordinateRegion(center: center, span: span)
    }
}
