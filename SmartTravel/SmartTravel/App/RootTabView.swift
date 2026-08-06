import SwiftUI

struct RootTabView: View {
    @State private var selectedTab = 0
    @State private var savingsDistanceKilometers: Double?

    var body: some View {
        TabView(selection: $selectedTab) {
            RoutePlannerView(savingsDistanceKilometers: Binding(
                get: { savingsDistanceKilometers },
                set: { newValue in
                    savingsDistanceKilometers = newValue
                    if newValue != nil {
                        selectedTab = 1
                    }
                }
            ))
            .tabItem {
                Label("Route", systemImage: "map")
            }
            .tag(0)

            SavingsView(incomingDistanceKilometers: $savingsDistanceKilometers)
                .tabItem {
                    Label("Savings", systemImage: "leaf")
                }
                .tag(1)

            GarageView()
                .tabItem {
                    Label("Garage", systemImage: "car")
                }
                .tag(2)

            TripHistoryView()
                .tabItem {
                    Label("Trips", systemImage: "list.bullet")
                }
                .tag(3)

            EmissionsSummaryView()
                .tabItem {
                    Label("Emissions", systemImage: "chart.bar")
                }
                .tag(4)
        }
        .tint(Color(red: 0.12, green: 0.45, blue: 0.55))
    }
}
