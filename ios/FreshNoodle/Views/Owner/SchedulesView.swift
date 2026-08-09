import SwiftUI

struct SchedulesView: View {
    @StateObject private var viewModel = ScheduleListViewModel()
    @State private var showAddSchedule = false

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading && viewModel.schedules.isEmpty {
                    ProgressView()
                } else if viewModel.schedules.isEmpty {
                    ContentUnavailableView(
                        "No Schedules",
                        systemImage: "calendar",
                        description: Text("Add a recurring schedule to track which customers are due for a delivery.")
                    )
                } else {
                    List {
                        ErrorBanner(message: viewModel.errorMessage)
                        ForEach(viewModel.schedules) { schedule in
                            ScheduleRow(schedule: schedule)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Schedules")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showAddSchedule = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showAddSchedule) {
                AddScheduleSheet(viewModel: viewModel)
            }
            .refreshable { await viewModel.load() }
            .task { await viewModel.load() }
        }
    }
}

private struct ScheduleRow: View {
    let schedule: Schedule

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(schedule.customer?.name ?? "Unknown customer").font(.headline)
            if let locationName = schedule.location?.name ?? schedule.location?.address {
                Text(locationName).font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Text("Every \(schedule.frequencyDays) day(s)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if let nextExpectedAt = schedule.nextExpectedAt {
                    Text(nextExpectedAt.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle((schedule.isOverdue ?? false) ? .red : .secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

private struct AddScheduleSheet: View {
    @ObservedObject var viewModel: ScheduleListViewModel
    @Environment(\.dismiss) private var dismiss
    @StateObject private var customerListViewModel = CustomerListViewModel()

    @State private var selectedCustomer: Customer?
    @State private var selectedLocationId: String?
    @State private var frequencyDaysText = "7"
    @State private var notes = ""
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Customer") {
                    Picker("Customer", selection: $selectedCustomer) {
                        Text("Select a customer").tag(Customer?.none)
                        ForEach(customerListViewModel.customers) { customer in
                            Text(customer.name).tag(Customer?.some(customer))
                        }
                    }
                }

                if let selectedCustomer, let locations = selectedCustomer.locations, !locations.isEmpty {
                    Section("Location (optional)") {
                        Picker("Location", selection: $selectedLocationId) {
                            Text("Any location").tag(String?.none)
                            ForEach(locations) { location in
                                Text(location.name ?? "Unnamed").tag(String?.some(location.id))
                            }
                        }
                    }
                }

                Section("Cadence") {
                    TextField("Frequency (days)", text: $frequencyDaysText)
                        .keyboardType(.numberPad)
                    TextField("Notes (optional)", text: $notes)
                }

                ErrorBanner(message: viewModel.errorMessage)
            }
            .navigationTitle("New Schedule")
            .navigationBarTitleDisplayMode(.inline)
            .task { await customerListViewModel.load() }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let selectedCustomer, let frequencyDays = Int(frequencyDaysText), frequencyDays > 0 else { return }
                        isSaving = true
                        Task {
                            if await viewModel.addSchedule(
                                customerId: selectedCustomer.id,
                                locationId: selectedLocationId,
                                frequencyDays: frequencyDays,
                                notes: notes
                            ) {
                                dismiss()
                            }
                            isSaving = false
                        }
                    }
                    .disabled(selectedCustomer == nil || Int(frequencyDaysText) == nil || isSaving)
                }
            }
        }
    }
}
