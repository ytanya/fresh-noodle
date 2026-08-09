# Fresh Noodle backend

Node.js + TypeScript + Express + PostgreSQL (via Prisma) API for the Fresh Noodle
delivery app. See the repo root `AGENTS.md` for the full stack rationale and the
customer/location matching algorithm writeup.

## Local development

Requires Docker (for Postgres) and Node 20+.

```bash
cp .env.example .env
docker compose up -d          # starts Postgres on :5432
npm install
npx prisma migrate deploy     # applies prisma/migrations/ to the database
npm run seed                  # optional: creates a demo owner/shipper/customer
npm run dev                   # starts the API on :4000 (see PORT in .env)
```

Demo accounts created by `npm run seed` (password `password123`):
- `owner@freshnoodle.test` (OWNER role)
- `shipper@freshnoodle.test` (SHIPPER role)

## Scripts

| Script | Purpose |
|---|---|
| `npm run dev` | Run the API with hot reload |
| `npm run build` / `npm start` | Compile to `dist/` and run the compiled server |
| `npm test` | Run the Jest test suite (no database required — see below) |
| `npm run lint` / `npm run typecheck` | ESLint / `tsc --noEmit` |
| `npm run prisma:migrate` | Create/apply a Prisma migration against a running Postgres |

## Testing without a live database

The core delivery-capture flow (`src/services/deliveryService.ts` +
`src/services/matching.ts`) is written against a `DeliveryRepository` port
(`src/domain/repository.ts`), with two implementations:

- `PrismaRepository` — real Postgres-backed implementation used by the Express app.
- `InMemoryRepository` — in-memory test double used by `tests/deliveryFlow.test.ts`.

This lets `npm test` exercise the full capture → match → review-queue →
resolve → payment → schedule-update flow without any external services. The
matching algorithm itself (`tests/matching.test.ts`) is pure functions with no
dependencies at all.

## API surface

All routes except `/health` and `/auth/*` require `Authorization: Bearer <jwt>`.

- `POST /auth/register`, `POST /auth/login`
- `POST /deliveries` (SHIPPER, multipart with `photo` file) — capture a delivery
- `GET /deliveries` (filters: `status`, `shipperId`, `customerId`, `from`, `to`) —
  shippers see their own; owners see all. `?status=PENDING_REVIEW` is the review queue.
- `GET /deliveries/:id`
- `POST /deliveries/:id/payment` (SHIPPER) — record a payment collected
- `POST /deliveries/:id/resolve` (OWNER) — `{ customerId, locationId }` or `{ newCustomer }`
- `GET/POST /customers`, `GET /customers/:id`, `POST /customers/:id/locations`,
  `GET /customers/:id/payments` (OWNER)
- `GET/POST /schedules`, `PATCH /schedules/:id` (OWNER)
- `GET /performance/shippers` (OWNER), `GET /performance/me` (SHIPPER)

## Known simplifications (first version)

- Registration is open (`POST /auth/register` accepts any role). A real v2 would
  gate account creation behind owner invites.
- Uploaded photos are stored on local disk under `uploads/`, served statically.
  Swap for S3/GCS-backed storage before running multi-instance/production.
- No pagination on list endpoints yet — fine at MVP data volumes, worth adding
  before this scales past a few thousand deliveries.
