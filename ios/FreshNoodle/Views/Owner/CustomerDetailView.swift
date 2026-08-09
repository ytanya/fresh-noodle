import SwiftUI

struct CustomerDetailView: View {
    let customerId: String
    let customerName: String

    @StateObject private var viewModel: CustomerDetailViewModel
    @State private var showAddLocation = false

    init(customerId: String, customerName: String) {
        self.customerId = customerId
        self.customerName = customerName
        _viewModel = StateObject(wrappedValue: CustomerDetailViewModel(customerId: customerId))
    }

    var body: some View {
        List {
            ErrorBanner(message: viewModel.errorMessage)

            if let customer = viewModel.customer {
                Section("Details") {
                    if let phone = customer.phone, !phone.isEmpty {
                        LabeledContent("Phone", value: phone)
                    }
                    if let notes = customer.notes, !notes.isEmpty {
                        LabeledContent("Notes", value: notes)
                    }
                }

                Section("Locations") {
                    if let locations = customer.locations, !locations.isEmpty {
                        ForEach(locations) { location in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(location.name ?? "Unnamed location")
                                if let address = location.address, !address.isEmpty {
                                    Text(address).font(.caption).foregroundStyle(.secondary)
                                }
                                Text(String(format: "%.5f, %.5f", location.latitude, location.longitude))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } else {
                        Text("No locations yet").foregroundStyle(.secondary)
                    }
                    Button("Add Location") { showAddLocation = true }
                }

                Section("Payments") {
                    LabeledContent("Total collected", value: viewModel.totalCollected.formatted(.number.precision(.fractionLength(0))))
                    if viewModel.payments.isEmpty {
                        Text("No payments recorded yet").foregroundStyle(.secondary)
                    } else {
                        ForEach(viewModel.payments) { payment in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(payment.method.displayName)
                                    Text(payment.collectedAt.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(payment.amount.formatted(.number.precision(.fractionLength(0))))
                            }
                        }
                    }
                }
            } else if viewModel.isLoading {
                ProgressView()
            }
        }
        .navigationTitle(customerName)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAddLocation) {
            AddLocationSheet(viewModel: viewModel)
        }
        .task { await viewModel.load() }
    }
}

private struct AddLocationSheet: View {
    @ObservedObject var viewModel: CustomerDetailViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var address = ""
    @State private var latitudeText = ""
    @State private var longitudeText = ""
    @State private var isSaving = false

    private var latitude: Double? { Double(latitudeText) }
    private var longitude: Double? { Double(longitudeText) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Store") {
                    TextField("Name (optional)", text: $name)
                    TextField("Address (optional)", text: $address)
                }
                Section("Coordinates") {
                    TextField("Latitude", text: $latitudeText)
                        .keyboardType(.decimalPad)
                    TextField("Longitude", text: $longitudeText)
                        .keyboardType(.decimalPad)
                }
            }
            .navigationTitle("New Location")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let latitude, let longitude else { return }
                        isSaving = true
                        Task {
                            if await viewModel.addLocation(name: name, address: address, latitude: latitude, longitude: longitude) {
                                dismiss()
                            }
                            isSaving = false
                        }
                    }
                    .disabled(latitude == nil || longitude == nil || isSaving)
                }
            }
        }
    }
}
