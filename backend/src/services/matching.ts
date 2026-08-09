/**
 * Customer/location matching for incoming deliveries.
 *
 * See AGENTS.md "Matching algorithm" section for the full rationale. Summary:
 *  - Auto-match when a captured GPS point lands within AUTO_MATCH_RADIUS_M of a
 *    known location — GPS drift outdoors is typically 5-20m, so 100m is a safe margin.
 *  - Otherwise, if a shipper-entered name hint scores well against a nearby (but not
 *    auto-match-close) location within NAME_ASSIST_RADIUS_M, also auto-match — handles
 *    large lots/plazas where the pin sits far from the actual door.
 *  - Otherwise, surface up to MAX_CANDIDATES ranked candidates within
 *    REVIEW_CANDIDATE_RADIUS_M for the owner's review queue. Beyond that radius nothing
 *    is suggested — the owner can still search manually if needed.
 */

export interface GeoPoint {
  latitude: number;
  longitude: number;
}

export interface KnownLocation extends GeoPoint {
  locationId: string;
  locationName: string | null;
  customerId: string;
  customerName: string;
}

export interface MatchCandidate {
  locationId: string;
  locationName: string | null;
  customerId: string;
  customerName: string;
  distanceMeters: number;
  nameScore: number;
}

export interface MatchDecision {
  status: "MATCHED" | "PENDING_REVIEW";
  customerId: string | null;
  locationId: string | null;
  candidates: MatchCandidate[];
}

export const AUTO_MATCH_RADIUS_M = 100;
export const NAME_ASSIST_RADIUS_M = 300;
export const NAME_ASSIST_MIN_SCORE = 0.6;
export const REVIEW_CANDIDATE_RADIUS_M = 1000;
export const MAX_CANDIDATES = 5;

const EARTH_RADIUS_M = 6371000;

/** Great-circle distance between two lat/lng points, in meters. */
export function haversineDistanceMeters(a: GeoPoint, b: GeoPoint): number {
  const toRad = (deg: number) => (deg * Math.PI) / 180;
  const dLat = toRad(b.latitude - a.latitude);
  const dLng = toRad(b.longitude - a.longitude);
  const lat1 = toRad(a.latitude);
  const lat2 = toRad(b.latitude);

  const sinDLat = Math.sin(dLat / 2);
  const sinDLng = Math.sin(dLng / 2);

  const h = sinDLat * sinDLat + Math.cos(lat1) * Math.cos(lat2) * sinDLng * sinDLng;
  const c = 2 * Math.atan2(Math.sqrt(h), Math.sqrt(1 - h));

  return EARTH_RADIUS_M * c;
}

function normalize(text: string): string[] {
  return text
    .toLowerCase()
    .replace(/[^a-z0-9\s]/g, " ")
    .split(/\s+/)
    .filter(Boolean);
}

/**
 * Simple token-overlap similarity in [0, 1]: fraction of the hint's tokens
 * that appear in the target's tokens. Cheap, explainable, no external deps —
 * good enough to break ties near an auto-match boundary, not meant as a
 * general-purpose fuzzy matcher.
 */
export function scoreNameMatch(hint: string | null | undefined, target: string | null | undefined): number {
  if (!hint || !target) return 0;
  const hintTokens = normalize(hint);
  const targetTokens = new Set(normalize(target));
  if (hintTokens.length === 0 || targetTokens.size === 0) return 0;

  const matches = hintTokens.filter((t) => targetTokens.has(t)).length;
  return matches / hintTokens.length;
}

export interface MatchHint {
  nameHint?: string | null;
  addressHint?: string | null;
}

/** Rank every known location by distance from the captured point, nearest first. */
export function rankCandidates(
  capturedPoint: GeoPoint,
  hint: MatchHint,
  knownLocations: KnownLocation[]
): MatchCandidate[] {
  return knownLocations
    .map((loc) => {
      const distanceMeters = haversineDistanceMeters(capturedPoint, loc);
      const nameScore = Math.max(
        scoreNameMatch(hint.nameHint, loc.locationName),
        scoreNameMatch(hint.nameHint, loc.customerName),
        scoreNameMatch(hint.addressHint, loc.locationName)
      );
      return {
        locationId: loc.locationId,
        locationName: loc.locationName,
        customerId: loc.customerId,
        customerName: loc.customerName,
        distanceMeters,
        nameScore,
      };
    })
    .sort((a, b) => a.distanceMeters - b.distanceMeters);
}

/** Decide whether a delivery auto-matches an existing customer/location or needs review. */
export function decideMatch(
  capturedPoint: GeoPoint,
  hint: MatchHint,
  knownLocations: KnownLocation[]
): MatchDecision {
  const ranked = rankCandidates(capturedPoint, hint, knownLocations);
  const nearest = ranked[0];

  if (nearest && nearest.distanceMeters <= AUTO_MATCH_RADIUS_M) {
    return {
      status: "MATCHED",
      customerId: nearest.customerId,
      locationId: nearest.locationId,
      candidates: ranked.slice(0, MAX_CANDIDATES),
    };
  }

  if (
    nearest &&
    nearest.distanceMeters <= NAME_ASSIST_RADIUS_M &&
    nearest.nameScore >= NAME_ASSIST_MIN_SCORE
  ) {
    return {
      status: "MATCHED",
      customerId: nearest.customerId,
      locationId: nearest.locationId,
      candidates: ranked.slice(0, MAX_CANDIDATES),
    };
  }

  const candidates = ranked
    .filter((c) => c.distanceMeters <= REVIEW_CANDIDATE_RADIUS_M)
    .slice(0, MAX_CANDIDATES);

  return {
    status: "PENDING_REVIEW",
    customerId: null,
    locationId: null,
    candidates,
  };
}
