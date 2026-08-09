# Fresh Noodle — agent memory

Native iOS app (shipper + business-owner roles) for tracking daily fresh-noodle
deliveries: photo + auto GPS/time capture, weight, payment collected,
customer/location matching with an owner review queue, delivery history,
customer payment tracking, delivery schedules, and shipper performance.

## Stack and why

- **Backend**: Node.js + TypeScript + Express + PostgreSQL via Prisma (`backend/`).
  Chosen over a managed backend (Firebase/etc.) because the domain has real
  relational structure (customers → locations → deliveries → payments/schedules)
  and the matching logic needs server-side geospatial computation (haversine
  distance) that's awkward to express well in most managed-backend query
  languages. A plain typed REST API keeps that logic in one testable place.
- **Mobile**: Swift/SwiftUI, iOS 17+, MVVM (`ios/FreshNoodle/`). Single app with
  role-gated views (shipper vs. owner) rather than a separate admin web app —
  the review queue and admin views are simple CRUD/list screens that don't need
  a separate client, and one codebase is less to maintain for a first version.
- **Xcode project**: generated via [XcodeGen](https://github.com/yonaskolb/XcodeGen)
  from `ios/project.yml` rather than a committed `.xcodeproj` — smaller diffs,
  no merge conflicts on the project file.

## Repo layout

- `backend/` — API server. See `backend/README.md` for setup, scripts, and the
  full route list. Data model: `backend/prisma/schema.prisma`.
- `ios/FreshNoodle/` — the app (`App/`, `Models/`, `Services/`, `ViewModels/`,
  `Views/{Auth,Shared,Shipper,Owner}/`, `Resources/Info.plist`).
- `ios/FreshNoodleTests/` — XCTest target (model decoding, capture-flow
  validation gating, search filtering, match-candidate display).
- `ios/project.yml` — XcodeGen project spec.

## Building the iOS app

This project was authored in a Linux sandbox with **no Swift toolchain, no
Xcode, and no xcodegen available** — the Swift code has been carefully
reviewed by hand but never compiled. On a Mac, before opening the project:

```bash
brew install xcodegen   # if not already installed
cd ios && xcodegen generate
open FreshNoodle.xcodeproj
```

`AppConfig.baseURL` (`ios/FreshNoodle/Services/AppConfig.swift`) points at
`http://localhost:4000`. The Simulator can reach a Mac's `localhost` directly;
a physical device needs the Mac's LAN IP instead. Run the backend first (see
`backend/README.md`) and seed it (`npm run seed`) for demo login credentials.
If the very first build reports Swift errors, fix them there — nothing in
this codebase has verified them by actually compiling.

## Customer/location matching algorithm

Implemented in `backend/src/services/matching.ts` (unit-tested in
`backend/tests/matching.test.ts`); this is the product-judgment call made for
this task:

1. **Auto-match** if the captured GPS point is within **100m** of a known
   location (`AUTO_MATCH_RADIUS_M`) — typical outdoor GPS drift is 5–20m, so
   100m gives margin without risking cross-store false positives on closely
   spaced stores.
2. Otherwise, auto-match if a shipper-entered store-name hint scores well
   (token-overlap ≥ 0.6) against a location within **300m**
   (`NAME_ASSIST_RADIUS_M`) — handles large lots/plazas where the GPS pin
   lands far from the actual door but the shipper can name the store.
3. Otherwise, the delivery goes to **`PENDING_REVIEW`** with up to 5 ranked
   nearby candidates (within 1km) attached as a snapshot (`matchCandidates`)
   for the owner's review queue — never silently filed.

Tradeoff: this is deliberately conservative (a fixed-radius + simple
token-overlap heuristic, no ML/geocoding) so an owner can always reason about
*why* something needs review; it costs some auto-match rate on ambiguous
first-time deliveries at brand-new locations, which is expected and handled by
the review queue.

**Resolving a review-queue item**: the owner can link to an existing
customer/location, or create a brand-new customer (`POST
/deliveries/:id/resolve`). "Link a new location to an already-known customer"
(the location itself is new, but the customer isn't) is composed client-side
from two existing, separately-tested endpoints — `POST
/customers/:id/locations` then the existing-location resolve call — rather
than adding a third backend resolve variant for that one path
(`ios/FreshNoodle/ViewModels/ReviewResolveViewModel.swift`).

## Known simplifications (first version)

- Registration is open (any role, no invite gate) — see `backend/README.md`.
- Delivery photos are stored on local disk (`backend/uploads/`), served
  statically — fine for one backend instance, not for multi-instance/production.
- No pagination on list endpoints yet.
- `POST /deliveries` and `POST /deliveries/:id/resolve` responses don't include
  relations (customer/location/payments), so the iOS success/resolve screens
  intentionally show generic confirmation text rather than the matched
  customer's name; the delivery list/detail endpoints do include relations.

## Testing

- Backend: `cd backend && npm test` (Jest, no live DB needed — see
  `backend/README.md` "Testing without a live database"). `npm run lint` /
  `npm run typecheck` / `npm run build` for the rest of the gate.
- iOS: `ios/FreshNoodleTests/` runs via Xcode/`xcodebuild test` on macOS — not
  runnable in this sandbox (see "Building the iOS app" above).

## Maintaining this file

Keep this file for knowledge useful to almost every future agent session in this project.
Do not repeat what the codebase already shows; point to the authoritative file or command instead.
Prefer rewriting or pruning existing entries over appending new ones.
When updating this file, preserve this bar for all agents and keep entries concise.
