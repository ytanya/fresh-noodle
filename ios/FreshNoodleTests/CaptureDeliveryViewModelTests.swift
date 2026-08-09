import CoreLocation
import UIKit
import XCTest
@testable import FreshNoodle

/// Covers the client-side half of the core delivery flow: a shipper can't
/// submit until a photo, an auto-captured GPS fix, an auto-captured
/// timestamp, and a positive weight are all present, and (when the payment
/// toggle is on) a positive payment amount too. The server-side counterpart
/// of this flow (capture -> match/queue -> resolve -> payment -> schedule)
/// is covered by `backend/tests/deliveryFlow.test.ts`.
@MainActor
final class CaptureDeliveryViewModelTests: XCTestCase {
    private func samplePhoto() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4))
        return renderer.image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        }
    }

    private func makeViewModelReadyForWeightEntry() -> CaptureDeliveryViewModel {
        let viewModel = CaptureDeliveryViewModel()
        viewModel.photo = samplePhoto()
        viewModel.capturedLocation = CLLocation(latitude: 21.0285, longitude: 105.8542)
        viewModel.capturedAt = Date()
        return viewModel
    }

    func testCannotSubmitBeforePhotoLocationAndTimeAreCaptured() {
        let viewModel = CaptureDeliveryViewModel()
        viewModel.weightKgText = "12.5"
        XCTAssertFalse(viewModel.canSubmit, "photo/location/time haven't been captured yet")
    }

    func testCannotSubmitWithoutAPositiveWeight() {
        let viewModel = makeViewModelReadyForWeightEntry()

        viewModel.weightKgText = ""
        XCTAssertFalse(viewModel.canSubmit)

        viewModel.weightKgText = "0"
        XCTAssertFalse(viewModel.canSubmit)

        viewModel.weightKgText = "-3"
        XCTAssertFalse(viewModel.canSubmit)

        viewModel.weightKgText = "12.5"
        XCTAssertTrue(viewModel.canSubmit)
    }

    func testCollectingPaymentRequiresAPositiveAmount() {
        let viewModel = makeViewModelReadyForWeightEntry()
        viewModel.weightKgText = "10"
        viewModel.collectPayment = true

        viewModel.paymentAmountText = ""
        XCTAssertFalse(viewModel.canSubmit, "payment toggle is on but no amount was entered")

        viewModel.paymentAmountText = "0"
        XCTAssertFalse(viewModel.canSubmit)

        viewModel.paymentAmountText = "150000"
        XCTAssertTrue(viewModel.canSubmit)

        viewModel.collectPayment = false
        XCTAssertTrue(viewModel.canSubmit, "turning the toggle back off should no longer require an amount")
    }

    func testStartOverClearsAllCaptureState() {
        let viewModel = makeViewModelReadyForWeightEntry()
        viewModel.weightKgText = "10"
        viewModel.collectPayment = true
        viewModel.paymentAmountText = "5000"
        viewModel.nameHint = "Noodle House"

        viewModel.startOver()

        XCTAssertNil(viewModel.photo)
        XCTAssertNil(viewModel.capturedLocation)
        XCTAssertNil(viewModel.capturedAt)
        XCTAssertEqual(viewModel.weightKgText, "")
        XCTAssertEqual(viewModel.nameHint, "")
        XCTAssertFalse(viewModel.collectPayment)
        XCTAssertEqual(viewModel.paymentAmountText, "")
        XCTAssertFalse(viewModel.canSubmit)
    }
}
