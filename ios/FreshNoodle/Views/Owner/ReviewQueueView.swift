import SwiftUI

struct ReviewQueueView: View {
    @StateObject private var viewModel = ReviewQueueViewModel()

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading && viewModel.deliveries.isEmpty {
                    ProgressView()
                } else if viewModel.deliveries.isEmpty {
                    ContentUnavailableView(
                        "Review Queue Empty",
                        systemImage: "checkmark.circle",
                        description: Text("Every delivery has been matched to a customer and location.")
                    )
                } else {
                    List {
                        ErrorBanner(message: viewModel.errorMessage)
                        ForEach(viewModel.deliveries) { delivery in
                            NavigationLink(value: delivery) {
                                DeliveryRowView(delivery: delivery)
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Review Queue")
            .navigationDestination(for: Delivery.self) { delivery in
                ReviewResolveView(delivery: delivery) { _ in
                    viewModel.removeResolved(delivery.id)
                }
            }
            .refreshable { await viewModel.load() }
            .task { await viewModel.load() }
        }
    }
}
