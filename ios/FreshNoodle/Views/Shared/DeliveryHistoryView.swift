import SwiftUI

/// Searchable delivery history list. Used both for a shipper's own deliveries
/// and, with a `nil` status filter, for the owner's all-deliveries view.
struct DeliveryHistoryView: View {
    let title: String
    @StateObject private var viewModel: DeliveryHistoryViewModel

    init(title: String, statusFilter: DeliveryStatus? = nil) {
        self.title = title
        _viewModel = StateObject(wrappedValue: DeliveryHistoryViewModel(statusFilter: statusFilter))
    }

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading && viewModel.filteredDeliveries.isEmpty {
                    ProgressView()
                } else if viewModel.filteredDeliveries.isEmpty {
                    ContentUnavailableView(
                        "No Deliveries",
                        systemImage: "shippingbox",
                        description: Text(viewModel.searchText.isEmpty ? "Deliveries will show up here." : "No results for \"\(viewModel.searchText)\".")
                    )
                } else {
                    List {
                        ErrorBanner(message: viewModel.errorMessage)
                        ForEach(viewModel.filteredDeliveries) { delivery in
                            NavigationLink(value: delivery) {
                                DeliveryRowView(delivery: delivery)
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle(title)
            .navigationDestination(for: Delivery.self) { delivery in
                DeliveryDetailView(delivery: delivery)
            }
            .searchable(text: $viewModel.searchText, prompt: "Search customer, store, shipper")
            .refreshable { await viewModel.load() }
            .task { await viewModel.load() }
        }
    }
}
