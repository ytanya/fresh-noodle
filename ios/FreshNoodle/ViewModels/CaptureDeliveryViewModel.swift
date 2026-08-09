import CoreLocation
import Foundation
import UIKit

/// Drives the core shipper capture flow: photo -> auto GPS/time -> weight ->
/// optional payment -> submit. Location and timestamp are captured the moment
/// a photo comes back from the camera, so neither is ever hand-entered.
@MainActor
final class CaptureDeliveryViewModel: ObservableObject {
    @Published var photo: UIImage?
    // Not `private(set)`: FreshNoodleTests seeds these directly to exercise
    // `canSubmit`/`submit()` without driving a real CLLocationManager fix.
    @Published var capturedLocation: CLLocation?
    @Published var capturedAt: Date?

    @Published var weightKgText: String = ""
    @Published var nameHint: String = ""
    @Published var addressHint: String = ""

    @Published var collectPayment: Bool = false
    @Published var paymentAmountText: String = ""
    @Published var paymentMethod: PaymentMethod = .cash

    @Published private(set) var isCapturingLocation = false
    @Published private(set) var isSubmitting = false
    @Published var errorMessage: String?
    @Published private(set) var submittedDelivery: Delivery?

    private var weightKg: Double? {
        let value = Double(weightKgText)
        return (value ?? 0) > 0 ? value : nil
    }

    private var paymentAmount: Double? {
        let value = Double(paymentAmountText)
        return (value ?? 0) > 0 ? value : nil
    }

    var canSubmit: Bool {
        photo != nil
            && capturedLocation != nil
            && capturedAt != nil
            && weightKg != nil
            && (!collectPayment || paymentAmount != nil)
            && !isSubmitting
    }

    /// Called once the camera hands back a photo. Immediately requests a
    /// fresh GPS fix and stamps the current time — the shipper never types
    /// either one in.
    func handleCapturedPhoto(_ image: UIImage) async {
        photo = image
        errorMessage = nil
        isCapturingLocation = true
        defer { isCapturingLocation = false }

        do {
            capturedLocation = try await LocationService.shared.currentLocation()
            capturedAt = Date()
        } catch {
            errorMessage = friendlyMessage(for: error)
            photo = nil
        }
    }

    func startOver() {
        photo = nil
        capturedLocation = nil
        capturedAt = nil
        weightKgText = ""
        nameHint = ""
        addressHint = ""
        collectPayment = false
        paymentAmountText = ""
        paymentMethod = .cash
        errorMessage = nil
        submittedDelivery = nil
    }

    func submit() async {
        guard
            let photo,
            let location = capturedLocation,
            let capturedAt,
            let weightKg,
            let imageData = photo.jpegData(compressionQuality: 0.7)
        else {
            errorMessage = "Couldn't process the photo. Try capturing it again."
            return
        }

        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        var fields: [String: String] = [
            "capturedLatitude": String(location.coordinate.latitude),
            "capturedLongitude": String(location.coordinate.longitude),
            "capturedAt": ISO8601DateFormatter().string(from: capturedAt),
            "weightKg": String(weightKg),
        ]
        let trimmedName = nameHint.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAddress = addressHint.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedName.isEmpty { fields["nameHint"] = trimmedName }
        if !trimmedAddress.isEmpty { fields["addressHint"] = trimmedAddress }

        do {
            let delivery: Delivery = try await APIClient.shared.upload(
                "/deliveries",
                fields: fields,
                fileFieldName: "photo",
                fileName: "delivery.jpg",
                mimeType: "image/jpeg",
                fileData: imageData
            )

            if collectPayment, let paymentAmount {
                let _: Payment = try await APIClient.shared.request(
                    "/deliveries/\(delivery.id)/payment",
                    method: "POST",
                    body: PaymentRequest(amount: paymentAmount, method: paymentMethod)
                )
            }

            submittedDelivery = delivery
        } catch {
            errorMessage = friendlyMessage(for: error)
        }
    }

    private func friendlyMessage(for error: Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }
}
