import Foundation

enum Role: String, Codable, Hashable {
    case shipper = "SHIPPER"
    case owner = "OWNER"
}

struct User: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let email: String
    let role: Role
}

struct AuthResponse: Codable {
    let token: String
    let user: User
}
