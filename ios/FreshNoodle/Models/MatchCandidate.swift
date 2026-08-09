import Foundation

/// Mirrors the backend's `MatchCandidateRecord` snapshot stored on a
/// review-queue delivery: the nearby customers/locations the matcher
/// considered at capture time, for the owner to choose from.
struct MatchCandidate: Codable, Identifiable, Hashable {
    let customerId: String
    let customerName: String
    let locationId: String
    let locationName: String?
    let distanceMeters: Double
    let nameScore: Double

    var id: String { locationId }

    var distanceDisplay: String {
        if distanceMeters < 1000 {
            return String(format: "%.0f m away", distanceMeters)
        }
        return String(format: "%.1f km away", distanceMeters / 1000)
    }
}
