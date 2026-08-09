import XCTest
@testable import FreshNoodle

/// Verifies the app's Codable models line up with the JSON shapes the
/// backend actually returns (see backend/src/domain/types.ts and
/// backend/prisma/schema.prisma), using the same ISO-8601-with-fractional-
/// seconds date decoding APIClient applies to every response.
final class ModelDecodingTests: XCTestCase {
    private func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        let withFractional = ISO8601DateFormatter()
        withFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]

        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)
            if let date = withFractional.date(from: raw) { return date }
            if let date = plain.date(from: raw) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unrecognized date: \(raw)")
        }
        return decoder
    }

    func testDecodesAMatchedDeliveryWithRelations() throws {
        let json = """
        {
          "id": "d1", "shipperId": "s1", "customerId": "c1", "locationId": "l1",
          "status": "MATCHED", "photoUrl": "/uploads/photo.jpg",
          "capturedLatitude": 21.0285, "capturedLongitude": 105.8542,
          "capturedAt": "2026-08-08T09:00:00.000Z", "weightKg": 12.5,
          "nameHint": null, "addressHint": null, "matchCandidates": null,
          "resolvedById": null, "resolvedAt": null,
          "createdAt": "2026-08-08T09:00:01.000Z", "updatedAt": "2026-08-08T09:00:01.000Z",
          "customer": {
            "id": "c1", "name": "Noodle House Co", "phone": null, "notes": null,
            "createdAt": "2026-08-01T00:00:00.000Z", "updatedAt": "2026-08-01T00:00:00.000Z"
          },
          "location": {
            "id": "l1", "customerId": "c1", "name": "District 1", "address": null,
            "latitude": 21.0285, "longitude": 105.8542,
            "createdAt": "2026-08-01T00:00:00.000Z", "updatedAt": "2026-08-01T00:00:00.000Z"
          },
          "payments": [
            { "id": "p1", "deliveryId": "d1", "amount": 150000, "method": "CASH",
              "collectedAt": "2026-08-08T09:05:00.000Z", "createdAt": "2026-08-08T09:05:00.000Z" }
          ],
          "shipper": { "id": "s1", "name": "Minh" }
        }
        """.data(using: .utf8)!

        let delivery = try makeDecoder().decode(Delivery.self, from: json)

        XCTAssertEqual(delivery.status, .matched)
        XCTAssertEqual(delivery.customer?.name, "Noodle House Co")
        XCTAssertEqual(delivery.location?.name, "District 1")
        XCTAssertEqual(delivery.payments?.first?.amount, 150000)
        XCTAssertEqual(delivery.payments?.first?.method, .cash)
        XCTAssertEqual(delivery.shipper?.name, "Minh")
        XCTAssertEqual(delivery.weightKg, 12.5, accuracy: 0.0001)
    }

    func testDecodesAPendingReviewDeliveryWithMatchCandidates() throws {
        let json = """
        {
          "id": "d2", "shipperId": "s1", "customerId": null, "locationId": null,
          "status": "PENDING_REVIEW", "photoUrl": "/uploads/photo2.jpg",
          "capturedLatitude": 21.03, "capturedLongitude": 105.86,
          "capturedAt": "2026-08-08T09:00:00.000Z", "weightKg": 8,
          "nameHint": "Corner Shop", "addressHint": null,
          "matchCandidates": [
            { "customerId": "c1", "customerName": "Noodle House Co", "locationId": "l1",
              "locationName": "District 1", "distanceMeters": 220.5, "nameScore": 0.3 }
          ],
          "resolvedById": null, "resolvedAt": null,
          "createdAt": "2026-08-08T09:00:01.000Z", "updatedAt": "2026-08-08T09:00:01.000Z",
          "customer": null, "location": null, "payments": [], "shipper": null
        }
        """.data(using: .utf8)!

        let delivery = try makeDecoder().decode(Delivery.self, from: json)

        XCTAssertEqual(delivery.status, .pendingReview)
        XCTAssertNil(delivery.customer)
        XCTAssertEqual(delivery.matchCandidates?.count, 1)
        XCTAssertEqual(delivery.matchCandidates?.first?.locationName, "District 1")
        XCTAssertEqual(delivery.nameHint, "Corner Shop")
    }

    func testDecodesShipperPerformanceSummary() throws {
        let json = """
        { "shipperId": "s1", "deliveryCount": 14, "totalWeightKg": 182.5,
          "totalPaymentsCollected": 2350000, "name": "Minh", "email": "minh@example.com" }
        """.data(using: .utf8)!

        let summary = try makeDecoder().decode(ShipperPerformance.self, from: json)

        XCTAssertEqual(summary.deliveryCount, 14)
        XCTAssertEqual(summary.totalWeightKg, 182.5, accuracy: 0.0001)
        XCTAssertEqual(summary.id, "s1")
    }

    func testDecodesScheduleWithOverdueFlag() throws {
        let json = """
        { "id": "sch1", "customerId": "c1", "locationId": "l1", "frequencyDays": 7,
          "notes": null, "lastDeliveredAt": "2026-08-01T09:00:00.000Z",
          "nextExpectedAt": "2026-08-08T09:00:00.000Z",
          "createdAt": "2026-07-01T00:00:00.000Z", "updatedAt": "2026-08-01T09:00:00.000Z",
          "isOverdue": true, "customer": null, "location": null }
        """.data(using: .utf8)!

        let schedule = try makeDecoder().decode(Schedule.self, from: json)

        XCTAssertEqual(schedule.frequencyDays, 7)
        XCTAssertEqual(schedule.isOverdue, true)
    }
}
