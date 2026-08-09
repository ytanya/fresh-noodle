import SwiftUI

struct ShipperRootView: View {
    var body: some View {
        TabView {
            CaptureDeliveryView()
                .tabItem { Label("Deliver", systemImage: "camera.fill") }

            DeliveryHistoryView(title: "My Deliveries")
                .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }

            ShipperPerformanceView()
                .tabItem { Label("Performance", systemImage: "chart.bar.fill") }

            AccountView()
                .tabItem { Label("Account", systemImage: "person.crop.circle") }
        }
    }
}
