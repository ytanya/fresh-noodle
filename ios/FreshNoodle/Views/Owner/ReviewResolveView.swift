import SwiftUI

struct ReviewResolveView: View {
    let delivery: Delivery
    let onResolved: (Delivery) -> Void

    @StateObject private var viewModel = ReviewResolveViewModel()
    @Environment(\.dismiss) private var dismiss

    @State private var showNewCustomerForm = false
    @State private var showExistingCustomerPicker = false

    var body: some View {
        List {
            Section {
                RemotePhotoView(photoUrl: delivery.photoUrl)
                    .frame(height: 200)
                    .frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets())
            }

            Section("Captured details") {
                LabeledContent("Weight", value: String(format: "%.1f kg", delivery.weightKg))
                LabeledContent("Time", value: delivery.capturedAt.formatted(date: .abbreviated, time: .shortened))
                LabeledContent("GPS", value: String(format: "%.5f, %.5f", delivery.capturedLatitude, delivery.capturedLongitude))
                if let nameHint = delivery.nameHint, !nameHint.isEmpty {
                    LabeledContent("Store name (shipper entered)", value: nameHint)
                }
                if let addressHint = delivery.addressHint, !addressHint.isEmpty {
                    LabeledContent("Address (shipper entered)", value: addressHint)
                }
            }

            if let candidates = delivery.matchCandidates, !candidates.isEmpty {
                Section("Nearby candidates") {
                    ForEach(candidates) { candidate in
                        Button {
                            Task { await link(customerId: candidate.customerId, locationId: candidate.locationId) }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(candidate.customerName).font(.body)
                                Text("\(candidate.locationName ?? "Unnamed location") · \(candidate.distanceDisplay)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                }
            }

            Section("Resolve") {
                Button("Link to Existing Customer") {
                    showExistingCustomerPicker = true
                }
                Button("Create New Customer") {
                    showNewCustomerForm = true
                }
            }

            ErrorBanner(message: viewModel.errorMessage)

            if viewModel.isResolving {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Resolve Delivery")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showNewCustomerForm) {
            NewCustomerResolveSheet(defaultLocationName: delivery.nameHint) { name, phone, locationName in
                let resolved = await viewModel.resolveWithNewCustomer(
                    deliveryId: delivery.id,
                    name: name,
                    phone: phone,
                    locationName: locationName
                )
                handleResolved(resolved)
            }
        }
        .sheet(isPresented: $showExistingCustomerPicker) {
            ExistingCustomerPickerSheet(
                viewModel: viewModel,
                defaultLocationName: delivery.nameHint,
                defaultAddress: delivery.addressHint
            ) { customerId, locationName, address in
                let resolved = await viewModel.resolveWithNewLocation(
                    delivery: delivery,
                    customerId: customerId,
                    locationName: locationName,
                    address: address
                )
                handleResolved(resolved)
            }
        }
    }

    private func link(customerId: String, locationId: String) async {
        let resolved = await viewModel.resolveWithExistingLocation(
            deliveryId: delivery.id,
            customerId: customerId,
            locationId: locationId
        )
        handleResolved(resolved)
    }

    private func handleResolved(_ resolved: Delivery?) {
        guard let resolved else { return }
        onResolved(resolved)
        dismiss()
    }
}

private struct NewCustomerResolveSheet: View {
    let defaultLocationName: String?
    let onSave: (String, String?, String?) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var phone = ""
    @State private var locationName = ""
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("Customer name", text: $name)
                TextField("Phone (optional)", text: $phone)
                TextField("Location name (optional)", text: $locationName)
            }
            .navigationTitle("New Customer")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { locationName = defaultLocationName ?? "" }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        isSaving = true
                        Task {
                            await onSave(name, phone, locationName)
                            isSaving = false
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || isSaving)
                }
            }
        }
    }
}

private struct ExistingCustomerPickerSheet: View {
    @ObservedObject var viewModel: ReviewResolveViewModel
    let defaultLocationName: String?
    let defaultAddress: String?
    let onLink: (String, String?, String?) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selectedCustomer: Customer?
    @State private var searchText = ""
    @State private var locationName = ""
    @State private var address = ""
    @State private var isSaving = false

    private var filteredCustomers: [Customer] {
        guard !searchText.isEmpty else { return viewModel.customers }
        return viewModel.customers.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let selectedCustomer {
                    Form {
                        Section("New location for \(selectedCustomer.name)") {
                            TextField("Location name (optional)", text: $locationName)
                            TextField("Address (optional)", text: $address)
                        }
                        Section {
                            Button("Choose a different customer") { self.selectedCustomer = nil }
                        }
                    }
                } else {
                    List(filteredCustomers) { customer in
                        Button {
                            selectedCustomer = customer
                            locationName = defaultLocationName ?? ""
                            address = defaultAddress ?? ""
                        } label: {
                            VStack(alignment: .leading) {
                                Text(customer.name).foregroundStyle(.primary)
                                if let phone = customer.phone {
                                    Text(phone).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .searchable(text: $searchText, prompt: "Search customers")
                    .overlay {
                        if viewModel.isLoadingCustomers {
                            ProgressView()
                        } else if viewModel.customers.isEmpty {
                            ContentUnavailableView("No Customers Yet", systemImage: "person.2")
                        }
                    }
                }
            }
            .navigationTitle("Existing Customer")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.loadCustomers() }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                if selectedCustomer != nil {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Link") {
                            guard let selectedCustomer else { return }
                            isSaving = true
                            Task {
                                await onLink(selectedCustomer.id, locationName, address)
                                isSaving = false
                            }
                        }
                        .disabled(isSaving)
                    }
                }
            }
        }
    }
}
