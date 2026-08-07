import MapKit
import SwiftData
import SwiftUI

struct MapView: View {
    @StateObject private var viewModel = MapViewModel()
    @EnvironmentObject private var locationService: LocationService
    @Query(filter: #Predicate<Vehicle> { $0.isActive }) private var activeVehicles: [Vehicle]

    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var showingSearch = false
    @State private var showingSettings = false
    @State private var mapStyleIndex = 0
    @State private var sheetDetent: PresentationDetent = .fraction(0.42)

    private let mapStyles: [MapStyle] = [.standard, .hybrid, .imagery]
    /// The bottom sheet covers roughly this much of the screen at its default detent, so routed
    /// content is inset to keep the polyline and both markers in the top ~45%.
    private let sheetBottomInsetFraction = 0.45

    var body: some View {
        ZStack {
            mapContent
                .ignoresSafeArea()

            VStack(spacing: 12) {
                topBar
                mapControls
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        // Before a destination is chosen, the prompt is a plain docked bar (via `safeAreaInset`),
        // not a real `.sheet` — small-height sheets presented from tab content are measured
        // against the full screen rather than the tab bar's safe area, so they visually overlap
        // and swallow taps on the tab bar. Once a route exists, the sheet's fraction-based detents
        // are tall enough to clear the tab bar entirely, so a real `.sheet` is safe to use there.
        .safeAreaInset(edge: .bottom) {
            if !viewModel.hasDestination {
                emptyPromptBar
            }
        }
        .sheet(isPresented: routeSheetPresented) {
            RouteBottomSheetView(viewModel: viewModel)
                .presentationDetents([.fraction(0.42), .fraction(0.9)], selection: $sheetDetent)
                .presentationBackgroundInteraction(.enabled)
                .interactiveDismissDisabled()
        }
        .sheet(isPresented: $showingSearch) {
            MapSearchSheet(viewModel: viewModel, originCoordinate: locationService.coordinate)
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
        .onAppear {
            locationService.requestPermissionIfNeeded()
            recenter()
            viewModel.updateActiveVehicle(activeVehicles.first)
        }
        .onChange(of: activeVehicles.first?.persistentModelID) { _, _ in
            viewModel.updateActiveVehicle(activeVehicles.first)
        }
        .onChange(of: viewModel.hasDestination) { _, hasDestination in
            if hasDestination {
                sheetDetent = .fraction(0.42)
            } else {
                recenter()
            }
        }
        .onChange(of: viewModel.currentRoute) { _, newRoute in
            guard let route = newRoute,
                  let region = MapViewModel.region(for: route.coordinates, bottomInsetFraction: sheetBottomInsetFraction)
            else { return }
            withAnimation {
                cameraPosition = .region(region)
            }
        }
    }

    private var routeSheetPresented: Binding<Bool> {
        Binding(
            get: { viewModel.hasDestination },
            set: { isPresented in
                if !isPresented { viewModel.clearDestination() }
            }
        )
    }

    private var emptyPromptBar: some View {
        Button {
            showingSearch = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                Text("Search for a destination")
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 16)
            .frame(height: 56)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .accessibilityIdentifier("mapEmptyPromptBar")
    }

    @ViewBuilder
    private var mapContent: some View {
        Map(position: $cameraPosition) {
            UserAnnotation()
            if let route = viewModel.currentRoute {
                if let destinationCoordinate = route.coordinates.last {
                    Marker(viewModel.resolvedDestination?.name ?? "Destination", coordinate: destinationCoordinate)
                        .tint(.red)
                }
                MapPolyline(coordinates: route.coordinates)
                    .stroke(viewModel.selectedMode.tint, lineWidth: 5)
            }
        }
        .mapStyle(mapStyles[mapStyleIndex])
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                showingSearch = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    Text(viewModel.hasDestination ? (viewModel.resolvedDestination?.name ?? "Search") : "Search Maps")
                        .foregroundStyle(viewModel.hasDestination ? .primary : .secondary)
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .frame(height: 48)
                .background(.regularMaterial)
                .clipShape(Capsule())
            }
            .accessibilityIdentifier("mapSearchBar")

            Button {
                showingSettings = true
            } label: {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(.secondary)
                    .frame(width: 48, height: 48)
                    .background(.regularMaterial)
                    .clipShape(Circle())
            }
            .accessibilityIdentifier("mapAvatarButton")
        }
    }

    private var mapControls: some View {
        HStack {
            Spacer()
            VStack(spacing: 0) {
                Button {
                    recenter()
                } label: {
                    Image(systemName: "location.fill")
                        .frame(width: 44, height: 44)
                }
                .accessibilityIdentifier("recenterButton")

                Divider().frame(width: 30)

                Button {
                    mapStyleIndex = (mapStyleIndex + 1) % mapStyles.count
                } label: {
                    Image(systemName: "square.3.layers.3d")
                        .frame(width: 44, height: 44)
                }
                .accessibilityIdentifier("mapStyleButton")
            }
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    private func recenter() {
        withAnimation {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: locationService.coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
                )
            )
        }
    }
}
