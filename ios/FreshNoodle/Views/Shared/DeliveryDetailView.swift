import SwiftUI

struct DeliveryDetailView: View {
    @State var delivery: Delivery
    @EnvironmentObject private var session: SessionStore
    @State private var showAddPayment = false

    private var totalPaid: Double {
        delivery.payments?.reduce(0) { $0 + $1.amount } ?? 0
    }

    private var canRecordPayment: Bool {
        session.currentUser?.role == .shipper && session.currentUser?.id == delivery.shipperId
    }

    var body: some View {
        List {
            Section {
                RemotePhotoView(photoUrl: delivery.photoUrl)
                    .frame(height: 220)
                    .frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets())
            }

            Section("Delivery") {
                LabeledContent("Status") {
                    Text(delivery.status == .matched ? "Matched" : "Pending review")
                        .foregroundStyle(delivery.status == .matched ? .green : .orange)
                }
                LabeledContent("Customer", value: delivery.customer?.name ?? "Not yet matched")
                if let locationLabel = delivery.location?.name ?? delivery.location?.address {
                    LabeledContent("Location", value: locationLabel)
                }
                LabeledContent("Weight", value: String(format: "%.1f kg", delivery.weightKg))
                LabeledContent("Captured", value: delivery.capturedAt.formatted(date: .abbreviated, time: .shortened))
                LabeledContent("GPS", value: String(format: "%.5f, %.5f", delivery.capturedLatitude, delivery.capturedLongitude))
                if let shipperName = delivery.shipper?.name {
                    LabeledContent("Shipper", value: shipperName)
                }
            }

            Section("Payments") {
                if let payments = delivery.payments, !payments.isEmpty {
                    ForEach(payments) { payment in
                        HStack {
                            Text(payment.method.displayName)
                            Spacer()
                            Text(payment.amount.formatted(.number.precision(.fractionLength(0))))
                        }
                    }
                    HStack {
                        Text("Total collected").fontWeight(.semibold)
                        Spacer()
                        Text(totalPaid.formatted(.number.precision(.fractionLength(0)))).fontWeight(.semibold)
                    }
                } else {
                    Text("No payment recorded yet").foregroundStyle(.secondary)
                }

                if canRecordPayment {
                    Button("Add Payment") { showAddPayment = true }
                }
            }
        }
        .navigationTitle("Delivery")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAddPayment) {
            AddPaymentSheet(deliveryId: delivery.id) { payment in
                var payments = delivery.payments ?? []
                payments.append(payment)
                delivery = Delivery(
                    id: delivery.id,
                    shipperId: delivery.shipperId,
                    customerId: delivery.customerId,
                    locationId: delivery.locationId,
                    status: delivery.status,
                    photoUrl: delivery.photoUrl,
                    capturedLatitude: delivery.capturedLatitude,
                    capturedLongitude: delivery.capturedLongitude,
                    capturedAt: delivery.capturedAt,
                    weightKg: delivery.weightKg,
                    nameHint: delivery.nameHint,
                    addressHint: delivery.addressHint,
                    matchCandidates: delivery.matchCandidates,
                    resolvedById: delivery.resolvedById,
                    resolvedAt: delivery.resolvedAt,
                    createdAt: delivery.createdAt,
                    updatedAt: delivery.updatedAt,
                    customer: delivery.customer,
                    location: delivery.location,
                    payments: payments,
                    shipper: delivery.shipper
                )
            }
        }
    }
}

private struct AddPaymentSheet: View {
    let deliveryId: String
    let onSaved: (Payment) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var amountText = ""
    @State private var method: PaymentMethod = .cash
    @State private var isSaving = false
    @State private var errorMessage: String?

    private var amount: Double? {
        let value = Double(amountText)
        return (value ?? 0) > 0 ? value : nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Amount", text: $amountText)
                        .keyboardType(.decimalPad)
                    Picker("Method", selection: $method) {
                        ForEach(PaymentMethod.allCases) { method in
                            Text(method.displayName).tag(method)
                        }
                    }
                }
                if let errorMessage {
                    ErrorBanner(message: errorMessage)
                }
            }
            .navigationTitle("Add Payment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .disabled(amount == nil || isSaving)
                }
            }
        }
    }

    private func save() async {
        guard let amount else { return }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            let payment: Payment = try await APIClient.shared.request(
                "/deliveries/\(deliveryId)/payment",
                method: "POST",
                body: PaymentRequest(amount: amount, method: method)
            )
            onSaved(payment)
            dismiss()
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }
}
