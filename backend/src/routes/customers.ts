import { Router } from "express";
import { z } from "zod";
import { prisma } from "../lib/prisma";
import { authenticate, requireRole } from "../middleware/auth";

const router = Router();

router.get("/", authenticate, requireRole("OWNER"), async (_req, res) => {
  const customers = await prisma.customer.findMany({
    include: { locations: true },
    orderBy: { name: "asc" },
  });
  res.json(customers);
});

router.get("/:id", authenticate, requireRole("OWNER"), async (req, res) => {
  const customer = await prisma.customer.findUnique({
    where: { id: (req.params.id as string) },
    include: { locations: true, schedules: true },
  });
  if (!customer) {
    res.status(404).json({ error: "customer not found" });
    return;
  }

  const paymentTotal = await prisma.payment.aggregate({
    where: { delivery: { customerId: customer.id } },
    _sum: { amount: true },
  });

  res.json({ ...customer, totalPaymentsCollected: paymentTotal._sum.amount ?? 0 });
});

const newCustomerSchema = z.object({
  name: z.string().min(1),
  phone: z.string().optional(),
  notes: z.string().optional(),
});

router.post("/", authenticate, requireRole("OWNER"), async (req, res) => {
  const parsed = newCustomerSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const customer = await prisma.customer.create({ data: parsed.data });
  res.status(201).json(customer);
});

const newLocationSchema = z.object({
  name: z.string().optional(),
  address: z.string().optional(),
  latitude: z.number(),
  longitude: z.number(),
});

router.post("/:id/locations", authenticate, requireRole("OWNER"), async (req, res) => {
  const parsed = newLocationSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const customer = await prisma.customer.findUnique({ where: { id: (req.params.id as string) } });
  if (!customer) {
    res.status(404).json({ error: "customer not found" });
    return;
  }
  const location = await prisma.location.create({ data: { customerId: customer.id, ...parsed.data } });
  res.status(201).json(location);
});

router.get("/:id/payments", authenticate, requireRole("OWNER"), async (req, res) => {
  const customer = await prisma.customer.findUnique({ where: { id: (req.params.id as string) } });
  if (!customer) {
    res.status(404).json({ error: "customer not found" });
    return;
  }
  const payments = await prisma.payment.findMany({
    where: { delivery: { customerId: customer.id } },
    include: { delivery: { include: { location: true } } },
    orderBy: { collectedAt: "desc" },
  });
  const total = payments.reduce((sum, p) => sum + p.amount, 0);
  res.json({ total, payments });
});

export default router;
