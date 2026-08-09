import SwiftUI

struct OwnerRootView: View {
    var body: some View {
        TabView {
            ReviewQueueView()
                .tabItem { Label("Review", systemImage: "tray.full.fill") }

            DeliveryHistoryView(title: "All Deliveries")
                .tabItem { Label("Deliveries", systemImage: "clock.arrow.circlepath") }

            CustomersListView()
                .tabItem { Label("Customers", systemImage: "person.2.fill") }

            SchedulesView()
                .tabItem { Label("Schedules", systemImage: "calendar") }

            OwnerPerformanceView()
                .tabItem { Label("Performance", systemImage: "chart.bar.fill") }

            AccountView()
                .tabItem { Label("Account", systemImage: "person.crop.circle") }
        }
    }
}
