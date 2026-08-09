import Foundation

struct Schedule: Codable, Identifiable, Hashable {
    let id: String
    let customerId: String
    let locationId: String?
    let frequencyDays: Int
    let notes: String?
    let lastDeliveredAt: Date?
    let nextExpectedAt: Date?
    let createdAt: Date
    let updatedAt: Date
    let isOverdue: Bool?
    let customer: Customer?
    let location: StoreLocation?
}

struct ShipperPerformance: Codable, Identifiable, Equatable {
    let shipperId: String
    let deliveryCount: Int
    let totalWeightKg: Double
    let totalPaymentsCollected: Double
    let name: String?
    let email: String?

    var id: String { shipperId }
}
