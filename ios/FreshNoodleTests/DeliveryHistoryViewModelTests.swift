import XCTest
@testable import FreshNoodle

final class DeliveryHistoryViewModelTests: XCTestCase {
    private func makeDelivery(
        customerName: String? = nil,
        locationName: String? = nil,
        shipperName: String? = nil,
        nameHint: String? = nil,
        status: DeliveryStatus = .matched
    ) -> Delivery {
        let now = Date()
        let customer = customerName.map {
            Customer(id: UUID().uuidString, name: $0, phone: nil, notes: nil, createdAt: now, updatedAt: now, locations: nil, totalPaymentsCollected: nil)
        }
        let location = locationName.map {
            StoreLocation(id: UUID().uuidString, customerId: customer?.id ?? UUID().uuidString, name: $0, address: nil, latitude: 0, longitude: 0, createdAt: now, updatedAt: now)
        }
        let shipper = shipperName.map { ShipperSummary(id: UUID().uuidString, name: $0) }

        return Delivery(
            id: UUID().uuidString,
            shipperId: shipper?.id ?? UUID().uuidString,
            customerId: customer?.id,
            locationId: location?.id,
            status: status,
            photoUrl: "/uploads/photo.jpg",
            capturedLatitude: 21.0285,
            capturedLongitude: 105.8542,
            capturedAt: now,
            weightKg: 10,
            nameHint: nameHint,
            addressHint: nil,
            matchCandidates: nil,
            resolvedById: nil,
            resolvedAt: nil,
            createdAt: now,
            updatedAt: now,
            customer: customer,
            location: location,
            payments: nil,
            shipper: shipper
        )
    }

    func testEmptySearchReturnsEverything() {
        let deliveries = [makeDelivery(customerName: "Noodle House"), makeDelivery(customerName: "Market Co")]
        XCTAssertEqual(DeliveryHistoryViewModel.filter(deliveries, matching: "").count, 2)
        XCTAssertEqual(DeliveryHistoryViewModel.filter(deliveries, matching: "   ").count, 2)
    }

    func testSearchMatchesCustomerNameCaseInsensitively() {
        let deliveries = [makeDelivery(customerName: "Noodle House"), makeDelivery(customerName: "Market Co")]
        let results = DeliveryHistoryViewModel.filter(deliveries, matching: "noodle")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.customer?.name, "Noodle House")
    }

    func testSearchMatchesLocationAndShipperAndNameHint() {
        let deliveries = [
            makeDelivery(customerName: "A", locationName: "Downtown Market"),
            makeDelivery(customerName: "B", shipperName: "Minh"),
            makeDelivery(customerName: "C", nameHint: "Corner Shop"),
            makeDelivery(customerName: "D"),
        ]

        XCTAssertEqual(DeliveryHistoryViewModel.filter(deliveries, matching: "downtown").count, 1)
        XCTAssertEqual(DeliveryHistoryViewModel.filter(deliveries, matching: "minh").count, 1)
        XCTAssertEqual(DeliveryHistoryViewModel.filter(deliveries, matching: "corner").count, 1)
    }

    func testSearchWithNoMatchesReturnsEmpty() {
        let deliveries = [makeDelivery(customerName: "Noodle House")]
        XCTAssertTrue(DeliveryHistoryViewModel.filter(deliveries, matching: "nonexistent").isEmpty)
    }

    func testPendingReviewDeliveryWithoutCustomerIsSearchableByNameHintOnly() {
        let pending = makeDelivery(nameHint: "Riverside Cafe", status: .pendingReview)
        XCTAssertEqual(DeliveryHistoryViewModel.filter([pending], matching: "riverside").count, 1)
        XCTAssertTrue(DeliveryHistoryViewModel.filter([pending], matching: "someone else").isEmpty)
    }
}
