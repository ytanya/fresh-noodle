import SwiftUI

struct ShipperPerformanceView: View {
    @StateObject private var viewModel = PerformanceViewModel(scope: .me)

    var body: some View {
        NavigationStack {
            Group {
                if let summary = viewModel.mySummary {
                    List {
                        ErrorBanner(message: viewModel.errorMessage)
                        Section {
                            PerformanceStatRow(label: "Deliveries", value: "\(summary.deliveryCount)")
                            PerformanceStatRow(label: "Total weight delivered", value: String(format: "%.1f kg", summary.totalWeightKg))
                            PerformanceStatRow(label: "Total payments collected", value: summary.totalPaymentsCollected.formatted(.number.precision(.fractionLength(0))))
                        }
                    }
                } else if viewModel.isLoading {
                    ProgressView()
                } else {
                    ErrorBanner(message: viewModel.errorMessage)
                }
            }
            .navigationTitle("My Performance")
            .refreshable { await viewModel.load() }
            .task { await viewModel.load() }
        }
    }
}

struct PerformanceStatRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            Text(value).fontWeight(.semibold)
        }
    }
}
