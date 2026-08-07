import SwiftData
import SwiftUI

@main
struct SmartTravelApp: App {
    @StateObject private var locationService = LocationService()

    /// Local-only SwiftData store. Account/cloud sync is intentionally not wired yet.
    private let modelContainer: ModelContainer = {
        let schema = Schema([Vehicle.self, Trip.self, Milestone.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(locationService)
        }
        .modelContainer(modelContainer)
    }
}
