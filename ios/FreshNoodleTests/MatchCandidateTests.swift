import XCTest
@testable import FreshNoodle

final class MatchCandidateTests: XCTestCase {
    private func makeCandidate(distanceMeters: Double) -> MatchCandidate {
        MatchCandidate(
            customerId: "c1",
            customerName: "Noodle House",
            locationId: "l1",
            locationName: "District 1",
            distanceMeters: distanceMeters,
            nameScore: 0.5
        )
    }

    func testDistanceUnderOneKilometerDisplaysInMeters() {
        XCTAssertEqual(makeCandidate(distanceMeters: 42).distanceDisplay, "42 m away")
        XCTAssertEqual(makeCandidate(distanceMeters: 999).distanceDisplay, "999 m away")
    }

    func testDistanceAtOrAboveOneKilometerDisplaysInKilometers() {
        XCTAssertEqual(makeCandidate(distanceMeters: 1000).distanceDisplay, "1.0 km away")
        XCTAssertEqual(makeCandidate(distanceMeters: 2500).distanceDisplay, "2.5 km away")
    }
}
