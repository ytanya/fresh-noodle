import { Router } from "express";
import { z } from "zod";
import { prisma } from "../lib/prisma";
import { authenticate, requireRole } from "../middleware/auth";

const router = Router();

// Owner-facing: list schedules with a computed "isOverdue" flag so the UI can
// surface who's due for a delivery without recomputing on the client.
router.get("/", authenticate, requireRole("OWNER"), async (_req, res) => {
  const schedules = await prisma.schedule.findMany({
    include: { customer: true, location: true },
    orderBy: { nextExpectedAt: "asc" },
  });
  const now = new Date();
  res.json(
    schedules.map((s) => ({
      ...s,
      isOverdue: s.nextExpectedAt ? s.nextExpectedAt < now : false,
    }))
  );
});

const newScheduleSchema = z.object({
  customerId: z.string(),
  locationId: z.string().optional(),
  frequencyDays: z.number().int().positive(),
  notes: z.string().optional(),
});

router.post("/", authenticate, requireRole("OWNER"), async (req, res) => {
  const parsed = newScheduleSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const customer = await prisma.customer.findUnique({ where: { id: parsed.data.customerId } });
  if (!customer) {
    res.status(404).json({ error: "customer not found" });
    return;
  }
  const schedule = await prisma.schedule.create({ data: parsed.data });
  res.status(201).json(schedule);
});

const updateScheduleSchema = z.object({
  frequencyDays: z.number().int().positive().optional(),
  notes: z.string().optional(),
});

router.patch("/:id", authenticate, requireRole("OWNER"), async (req, res) => {
  const parsed = updateScheduleSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  try {
    const schedule = await prisma.schedule.update({ where: { id: (req.params.id as string) }, data: parsed.data });
    res.json(schedule);
  } catch {
    res.status(404).json({ error: "schedule not found" });
  }
});

export default router;
