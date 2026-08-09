import SwiftUI

struct CaptureDeliveryView: View {
    @StateObject private var viewModel = CaptureDeliveryViewModel()
    @State private var showCamera = false

    var body: some View {
        NavigationStack {
            Group {
                if let delivery = viewModel.submittedDelivery {
                    CaptureSuccessView(delivery: delivery) {
                        viewModel.startOver()
                    }
                } else if viewModel.photo != nil {
                    CaptureDetailsForm(viewModel: viewModel)
                } else {
                    CaptureStartView(isCapturingLocation: viewModel.isCapturingLocation) {
                        showCamera = true
                    }
                }
            }
            .padding()
            .navigationTitle("New Delivery")
            .fullScreenCover(isPresented: $showCamera) {
                CameraCaptureView(
                    onCapture: { image in
                        showCamera = false
                        Task { await viewModel.handleCapturedPhoto(image) }
                    },
                    onCancel: { showCamera = false }
                )
                .ignoresSafeArea()
            }
        }
    }
}

private struct CaptureStartView: View {
    let isCapturingLocation: Bool
    let onStart: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "shippingbox")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("Ready for your next delivery")
                .font(.title3.weight(.semibold))
            Text("Take a photo at the drop-off. Location and time are captured automatically.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Spacer()
            Button(action: onStart) {
                if isCapturingLocation {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else {
                    Label("Start Delivery", systemImage: "camera.fill")
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(isCapturingLocation)
        }
    }
}

private struct CaptureDetailsForm: View {
    @ObservedObject var viewModel: CaptureDeliveryViewModel

    var body: some View {
        Form {
            if let photo = viewModel.photo {
                Section {
                    Image(uiImage: photo)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxHeight: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .frame(maxWidth: .infinity)
                }
            }

            Section("Captured automatically") {
                if viewModel.isCapturingLocation {
                    HStack {
                        ProgressView()
                        Text("Getting GPS location…")
                    }
                } else if let location = viewModel.capturedLocation, let capturedAt = viewModel.capturedAt {
                    LabeledContent("Location", value: String(format: "%.5f, %.5f", location.coordinate.latitude, location.coordinate.longitude))
                    LabeledContent("Time", value: capturedAt.formatted(date: .abbreviated, time: .shortened))
                }
            }

            Section("Delivered weight") {
                TextField("Weight (kg)", text: $viewModel.weightKgText)
                    .keyboardType(.decimalPad)
            }

            Section("Help us match this drop-off (optional)") {
                TextField("Store name", text: $viewModel.nameHint)
                TextField("Address", text: $viewModel.addressHint)
            }

            Section("Payment") {
                Toggle("Collected a payment", isOn: $viewModel.collectPayment)
                if viewModel.collectPayment {
                    TextField("Amount", text: $viewModel.paymentAmountText)
                        .keyboardType(.decimalPad)
                    Picker("Method", selection: $viewModel.paymentMethod) {
                        ForEach(PaymentMethod.allCases) { method in
                            Text(method.displayName).tag(method)
                        }
                    }
                }
            }

            if let errorMessage = viewModel.errorMessage {
                Section {
                    ErrorBanner(message: errorMessage)
                }
            }

            Section {
                Button {
                    Task { await viewModel.submit() }
                } label: {
                    if viewModel.isSubmitting {
                        ProgressView().frame(maxWidth: .infinity)
                    } else {
                        Text("Submit Delivery").frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(!viewModel.canSubmit)

                Button("Cancel", role: .destructive) {
                    viewModel.startOver()
                }
            }
        }
    }
}

private struct CaptureSuccessView: View {
    let delivery: Delivery
    let onStartAnother: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: delivery.status == .matched ? "checkmark.circle.fill" : "clock.badge.questionmark.fill")
                .font(.system(size: 56))
                .foregroundStyle(delivery.status == .matched ? .green : .orange)
            Text(delivery.status == .matched ? "Delivery recorded" : "Delivery saved")
                .font(.title3.weight(.semibold))
            Text(
                delivery.status == .matched
                    ? "Matched to the existing customer and store location."
                    : "We couldn't confidently match this location. It's been sent to the owner's review queue."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal)
            Spacer()
            Button(action: onStartAnother) {
                Label("Start Another Delivery", systemImage: "plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }
}
