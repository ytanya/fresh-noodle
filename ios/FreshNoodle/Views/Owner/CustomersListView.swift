import SwiftUI

struct CustomersListView: View {
    @StateObject private var viewModel = CustomerListViewModel()
    @State private var showAddCustomer = false

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading && viewModel.customers.isEmpty {
                    ProgressView()
                } else if viewModel.filteredCustomers.isEmpty {
                    ContentUnavailableView(
                        "No Customers",
                        systemImage: "person.2",
                        description: Text(viewModel.searchText.isEmpty ? "Customers created from the review queue, or added here, will show up." : "No results for \"\(viewModel.searchText)\".")
                    )
                } else {
                    List {
                        ErrorBanner(message: viewModel.errorMessage)
                        ForEach(viewModel.filteredCustomers) { customer in
                            NavigationLink(value: customer) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(customer.name).font(.headline)
                                    Text("\(customer.locations?.count ?? 0) location(s)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Customers")
            .navigationDestination(for: Customer.self) { customer in
                CustomerDetailView(customerId: customer.id, customerName: customer.name)
            }
            .searchable(text: $viewModel.searchText, prompt: "Search customers")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showAddCustomer = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddCustomer) {
                AddCustomerSheet(viewModel: viewModel)
            }
            .refreshable { await viewModel.load() }
            .task { await viewModel.load() }
        }
    }
}

private struct AddCustomerSheet: View {
    @ObservedObject var viewModel: CustomerListViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var phone = ""
    @State private var notes = ""
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)
                TextField("Phone (optional)", text: $phone)
                TextField("Notes (optional)", text: $notes)
            }
            .navigationTitle("New Customer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        isSaving = true
                        Task {
                            if await viewModel.createCustomer(name: name, phone: phone, notes: notes) != nil {
                                dismiss()
                            }
                            isSaving = false
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || isSaving)
                }
            }
        }
    }
}
