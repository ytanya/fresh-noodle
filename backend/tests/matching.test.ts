import {
  AUTO_MATCH_RADIUS_M,
  MAX_CANDIDATES,
  REVIEW_CANDIDATE_RADIUS_M,
  decideMatch,
  haversineDistanceMeters,
  scoreNameMatch,
} from "../src/services/matching";
import { KnownLocation } from "../src/services/matching";

describe("haversineDistanceMeters", () => {
  it("returns 0 for identical points", () => {
    const p = { latitude: 10, longitude: 10 };
    expect(haversineDistanceMeters(p, p)).toBe(0);
  });

  it("matches a known long-distance reference value (NYC to LA)", () => {
    const nyc = { latitude: 40.7128, longitude: -74.006 };
    const la = { latitude: 34.0522, longitude: -118.2437 };
    expect(haversineDistanceMeters(nyc, la)).toBeCloseTo(3935746, -3);
  });

  it("matches known short-distance reference values", () => {
    const origin = { latitude: 10, longitude: 10 };
    expect(haversineDistanceMeters(origin, { latitude: 10.00045, longitude: 10 })).toBeCloseTo(50, 0);
    expect(haversineDistanceMeters(origin, { latitude: 10.00135, longitude: 10 })).toBeCloseTo(150, 0);
    expect(haversineDistanceMeters(origin, { latitude: 10.0045, longitude: 10 })).toBeCloseTo(500, 0);
  });

  it("is symmetric", () => {
    const a = { latitude: 21.0285, longitude: 105.8542 };
    const b = { latitude: 21.03, longitude: 105.86 };
    expect(haversineDistanceMeters(a, b)).toBeCloseTo(haversineDistanceMeters(b, a), 6);
  });
});

describe("scoreNameMatch", () => {
  it("returns 0 when either input is missing", () => {
    expect(scoreNameMatch(null, "Downtown Market")).toBe(0);
    expect(scoreNameMatch("Downtown Market", undefined)).toBe(0);
  });

  it("returns 1 for an exact match regardless of case/punctuation", () => {
    expect(scoreNameMatch("Downtown Market", "downtown, market!")).toBe(1);
  });

  it("returns a partial score for partial token overlap", () => {
    const score = scoreNameMatch("Downtown Noodle Market", "Downtown Market");
    expect(score).toBeCloseTo(2 / 3, 5);
  });

  it("returns 0 for completely unrelated names", () => {
    expect(scoreNameMatch("Downtown Market", "Riverside Cafe")).toBe(0);
  });
});

const ORIGIN = { latitude: 10, longitude: 10 };

function locationAt(overrides: Partial<KnownLocation> & { latitude: number; longitude: number }): KnownLocation {
  return {
    locationId: "loc-1",
    locationName: "Downtown Market",
    customerId: "cust-1",
    customerName: "Downtown Market Co",
    ...overrides,
  };
}

describe("decideMatch", () => {
  it("auto-matches when the capture point is within the auto-match radius", () => {
    const nearby = { latitude: 10.00045, longitude: 10 }; // ~50m away
    const known = [locationAt({ latitude: nearby.latitude, longitude: nearby.longitude })];

    const decision = decideMatch(ORIGIN, {}, known);

    expect(decision.status).toBe("MATCHED");
    expect(decision.customerId).toBe("cust-1");
    expect(decision.locationId).toBe("loc-1");
  });

  it("queues for review with ranked candidates when just outside the auto-match radius and no name hint", () => {
    const farEnough = { latitude: 10.00135, longitude: 10 }; // ~150m away, beyond 100m auto-match
    const known = [locationAt({ latitude: farEnough.latitude, longitude: farEnough.longitude })];

    const decision = decideMatch(ORIGIN, {}, known);

    expect(decision.status).toBe("PENDING_REVIEW");
    expect(decision.customerId).toBeNull();
    expect(decision.candidates).toHaveLength(1);
    expect(decision.candidates[0].locationId).toBe("loc-1");
    expect(decision.candidates[0].distanceMeters).toBeGreaterThan(AUTO_MATCH_RADIUS_M);
  });

  it("auto-matches beyond the auto-match radius when a strong name hint is present within the assist radius", () => {
    const assistDistance = { latitude: 10.00135, longitude: 10 }; // ~150m, within NAME_ASSIST_RADIUS_M
    const known = [
      locationAt({
        latitude: assistDistance.latitude,
        longitude: assistDistance.longitude,
        locationName: "Downtown Noodle Market",
      }),
    ];

    const decision = decideMatch(ORIGIN, { nameHint: "Downtown Noodle Market" }, known);

    expect(decision.status).toBe("MATCHED");
    expect(decision.locationId).toBe("loc-1");
  });

  it("does not let a name hint rescue a match outside the name-assist radius", () => {
    const tooFar = { latitude: 10.0045, longitude: 10 }; // ~500m, beyond NAME_ASSIST_RADIUS_M
    const known = [
      locationAt({ latitude: tooFar.latitude, longitude: tooFar.longitude, locationName: "Downtown Noodle Market" }),
    ];

    const decision = decideMatch(ORIGIN, { nameHint: "Downtown Noodle Market" }, known);

    expect(decision.status).toBe("PENDING_REVIEW");
  });

  it("suggests no candidates beyond the review-candidate radius", () => {
    const wayTooFar = { latitude: 10.5, longitude: 10 }; // tens of km away
    const known = [locationAt({ latitude: wayTooFar.latitude, longitude: wayTooFar.longitude })];

    const decision = decideMatch(ORIGIN, {}, known);

    expect(decision.status).toBe("PENDING_REVIEW");
    expect(decision.candidates).toHaveLength(0);
  });

  it("handles an empty known-locations list", () => {
    const decision = decideMatch(ORIGIN, {}, []);
    expect(decision.status).toBe("PENDING_REVIEW");
    expect(decision.candidates).toHaveLength(0);
  });

  it("ranks multiple candidates nearest-first and caps at MAX_CANDIDATES", () => {
    const known: KnownLocation[] = Array.from({ length: MAX_CANDIDATES + 3 }, (_, i) =>
      locationAt({
        locationId: `loc-${i}`,
        customerId: `cust-${i}`,
        // spread candidates between 200m and ~2.7km, all within REVIEW_CANDIDATE_RADIUS_M except the last few
        latitude: 10 + 0.002 * (i + 1),
        longitude: 10,
      })
    );

    const decision = decideMatch(ORIGIN, {}, known);

    expect(decision.status).toBe("PENDING_REVIEW");
    expect(decision.candidates.length).toBeLessThanOrEqual(MAX_CANDIDATES);
    const distances = decision.candidates.map((c) => c.distanceMeters);
    expect(distances).toEqual([...distances].sort((a, b) => a - b));
    expect(decision.candidates[0].locationId).toBe("loc-0");
    for (const c of decision.candidates) {
      expect(c.distanceMeters).toBeLessThanOrEqual(REVIEW_CANDIDATE_RADIUS_M);
    }
  });

  it("prefers the nearer of two candidates when both are within auto-match radius", () => {
    const near = locationAt({ locationId: "near", customerId: "cust-near", latitude: 10.0001, longitude: 10 });
    const nearer = locationAt({ locationId: "nearer", customerId: "cust-nearer", latitude: 10.00002, longitude: 10 });

    const decision = decideMatch(ORIGIN, {}, [near, nearer]);

    expect(decision.status).toBe("MATCHED");
    expect(decision.locationId).toBe("nearer");
  });
});
