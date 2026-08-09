import SwiftUI

struct OwnerPerformanceView: View {
    @StateObject private var viewModel = PerformanceViewModel(scope: .allShippers)

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading && viewModel.allShippers.isEmpty {
                    ProgressView()
                } else if viewModel.allShippers.isEmpty {
                    ContentUnavailableView("No Shippers Yet", systemImage: "person.2")
                } else {
                    List {
                        ErrorBanner(message: viewModel.errorMessage)
                        ForEach(viewModel.allShippers) { shipper in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(shipper.name ?? shipper.email ?? "Shipper").font(.headline)
                                HStack {
                                    PerformanceStatRow(label: "Deliveries", value: "\(shipper.deliveryCount)")
                                }
                                HStack {
                                    PerformanceStatRow(label: "Weight", value: String(format: "%.1f kg", shipper.totalWeightKg))
                                }
                                HStack {
                                    PerformanceStatRow(label: "Collected", value: shipper.totalPaymentsCollected.formatted(.number.precision(.fractionLength(0))))
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Shipper Performance")
            .refreshable { await viewModel.load() }
            .task { await viewModel.load() }
        }
    }
}
