import Foundation

enum DeliveryStatus: String, Codable, Hashable {
    case matched = "MATCHED"
    case pendingReview = "PENDING_REVIEW"
}

struct ShipperSummary: Codable, Hashable, Identifiable {
    let id: String
    let name: String
}

struct Delivery: Codable, Identifiable, Hashable {
    let id: String
    let shipperId: String
    let customerId: String?
    let locationId: String?
    let status: DeliveryStatus
    let photoUrl: String
    let capturedLatitude: Double
    let capturedLongitude: Double
    let capturedAt: Date
    let weightKg: Double
    let nameHint: String?
    let addressHint: String?
    let matchCandidates: [MatchCandidate]?
    let resolvedById: String?
    let resolvedAt: Date?
    let createdAt: Date
    let updatedAt: Date

    // Present when the API includes relations (list/detail endpoints).
    let customer: Customer?
    let location: StoreLocation?
    let payments: [Payment]?
    let shipper: ShipperSummary?
}
