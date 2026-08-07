import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            MapView()
                .tabItem {
                    Label("Map", systemImage: "map")
                }

            EmissionsView()
                .tabItem {
                    Label("Emissions", systemImage: "leaf")
                }

            GarageView()
                .tabItem {
                    Label("Garage", systemImage: "car")
                }
        }
        .tint(Color(red: 0.12, green: 0.45, blue: 0.55))
    }
}
