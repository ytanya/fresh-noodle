import { Router } from "express";
import { prisma } from "../lib/prisma";
import { authenticate, requireRole } from "../middleware/auth";

const router = Router();

async function summarizeShipper(shipperId: string, from?: Date, to?: Date) {
  const where = {
    shipperId,
    ...(from || to ? { capturedAt: { ...(from ? { gte: from } : {}), ...(to ? { lte: to } : {}) } } : {}),
  };

  const [deliveryStats, payments] = await Promise.all([
    prisma.delivery.aggregate({ where, _count: { _all: true }, _sum: { weightKg: true } }),
    prisma.payment.aggregate({ where: { delivery: where }, _sum: { amount: true } }),
  ]);

  return {
    shipperId,
    deliveryCount: deliveryStats._count._all,
    totalWeightKg: deliveryStats._sum.weightKg ?? 0,
    totalPaymentsCollected: payments._sum.amount ?? 0,
  };
}

function parseRange(query: Record<string, string | undefined>) {
  return {
    from: query.from ? new Date(query.from) : undefined,
    to: query.to ? new Date(query.to) : undefined,
  };
}

// Owner view: every shipper's stats side by side.
router.get("/shippers", authenticate, requireRole("OWNER"), async (req, res) => {
  const { from, to } = parseRange(req.query as Record<string, string | undefined>);
  const shippers = await prisma.user.findMany({ where: { role: "SHIPPER" } });
  const summaries = await Promise.all(
    shippers.map(async (s) => ({ ...(await summarizeShipper(s.id, from, to)), name: s.name, email: s.email }))
  );
  res.json(summaries);
});

// Shipper self-view.
router.get("/me", authenticate, requireRole("SHIPPER"), async (req, res) => {
  const { from, to } = parseRange(req.query as Record<string, string | undefined>);
  res.json(await summarizeShipper(req.user!.id, from, to));
});

export default router;
