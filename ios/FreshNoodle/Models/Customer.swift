import Foundation

struct Customer: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let phone: String?
    let notes: String?
    let createdAt: Date
    let updatedAt: Date
    var locations: [StoreLocation]?
    var totalPaymentsCollected: Double?
}

/// Named `StoreLocation` (rather than `Location`) to avoid any confusion with
/// CoreLocation's `CLLocation` used by `LocationService`.
struct StoreLocation: Codable, Identifiable, Hashable {
    let id: String
    let customerId: String
    let name: String?
    let address: String?
    let latitude: Double
    let longitude: Double
    let createdAt: Date
    let updatedAt: Date
}
