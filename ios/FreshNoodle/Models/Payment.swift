import Foundation

enum PaymentMethod: String, Codable, CaseIterable, Identifiable, Hashable {
    case cash = "CASH"
    case transfer = "TRANSFER"
    case other = "OTHER"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .cash: return "Cash"
        case .transfer: return "Transfer"
        case .other: return "Other"
        }
    }
}

struct Payment: Codable, Identifiable, Hashable {
    let id: String
    let deliveryId: String
    let amount: Double
    let method: PaymentMethod
    let collectedAt: Date
    let createdAt: Date
}

/// Body for `POST /deliveries/:id/payment`.
struct PaymentRequest: Encodable {
    let amount: Double
    let method: PaymentMethod
}

struct CustomerPaymentsResponse: Codable {
    let total: Double
    let payments: [PaymentWithDelivery]
}

struct PaymentWithDelivery: Codable, Identifiable, Equatable {
    let id: String
    let deliveryId: String
    let amount: Double
    let method: PaymentMethod
    let collectedAt: Date
    let createdAt: Date
    let delivery: DeliveryPaymentContext?
}

struct DeliveryPaymentContext: Codable, Equatable {
    let location: StoreLocation?
}
