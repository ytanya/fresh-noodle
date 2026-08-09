import { Router } from "express";
import multer from "multer";
import path from "path";
import { randomUUID } from "crypto";
import { z } from "zod";
import { prisma } from "../lib/prisma";
import { authenticate, requireRole } from "../middleware/auth";
import { PrismaRepository } from "../repositories/prismaRepository";
import { DeliveryService, ConflictError, NotFoundError, ValidationError, AuthorizationError } from "../services/deliveryService";

const router = Router();
const repo = new PrismaRepository(prisma);
const deliveryService = new DeliveryService(repo);

const uploadDir = process.env.UPLOAD_DIR ?? "uploads";
const storage = multer.diskStorage({
  destination: (_req, _file, cb) => cb(null, uploadDir),
  filename: (_req, file, cb) => cb(null, `${randomUUID()}${path.extname(file.originalname) || ".jpg"}`),
});
const upload = multer({
  storage,
  limits: { fileSize: 15 * 1024 * 1024 },
  fileFilter: (_req, file, cb) => {
    if (!file.mimetype.startsWith("image/")) {
      cb(new Error("only image uploads are allowed"));
      return;
    }
    cb(null, true);
  },
});

function handleServiceError(err: unknown, res: import("express").Response): void {
  if (err instanceof ValidationError) {
    res.status(400).json({ error: err.message });
  } else if (err instanceof NotFoundError) {
    res.status(404).json({ error: err.message });
  } else if (err instanceof ConflictError) {
    res.status(409).json({ error: err.message });
  } else if (err instanceof AuthorizationError) {
    res.status(403).json({ error: err.message });
  } else {
    throw err;
  }
}

const captureSchema = z.object({
  capturedLatitude: z.coerce.number(),
  capturedLongitude: z.coerce.number(),
  capturedAt: z.coerce.date(),
  weightKg: z.coerce.number(),
  nameHint: z.string().optional(),
  addressHint: z.string().optional(),
});

router.post("/", authenticate, requireRole("SHIPPER"), upload.single("photo"), async (req, res) => {
  if (!req.file) {
    res.status(400).json({ error: "photo is required" });
    return;
  }
  const parsed = captureSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }

  try {
    const delivery = await deliveryService.captureDelivery({
      shipperId: req.user!.id,
      photoUrl: `/uploads/${req.file.filename}`,
      ...parsed.data,
    });
    res.status(201).json(delivery);
  } catch (err) {
    handleServiceError(err, res);
  }
});

router.get("/", authenticate, async (req, res) => {
  const { status, shipperId, customerId, from, to } = req.query as Record<string, string | undefined>;

  const where: Record<string, unknown> = {};
  if (req.user!.role === "SHIPPER") {
    where.shipperId = req.user!.id;
  } else if (shipperId) {
    where.shipperId = shipperId;
  }
  if (status) where.status = status;
  if (customerId) where.customerId = customerId;
  if (from || to) {
    where.capturedAt = {
      ...(from ? { gte: new Date(from) } : {}),
      ...(to ? { lte: new Date(to) } : {}),
    };
  }

  const deliveries = await prisma.delivery.findMany({
    where,
    orderBy: { capturedAt: "desc" },
    include: { customer: true, location: true, payments: true, shipper: { select: { id: true, name: true } } },
  });
  res.json(deliveries);
});

router.get("/:id", authenticate, async (req, res) => {
  const delivery = await prisma.delivery.findUnique({
    where: { id: (req.params.id as string) },
    include: { customer: true, location: true, payments: true, shipper: { select: { id: true, name: true } } },
  });
  if (!delivery) {
    res.status(404).json({ error: "delivery not found" });
    return;
  }
  if (req.user!.role === "SHIPPER" && delivery.shipperId !== req.user!.id) {
    res.status(403).json({ error: "not your delivery" });
    return;
  }
  res.json(delivery);
});

const paymentSchema = z.object({
  amount: z.coerce.number(),
  method: z.enum(["CASH", "TRANSFER", "OTHER"]).default("CASH"),
});

router.post("/:id/payment", authenticate, requireRole("SHIPPER"), async (req, res) => {
  const parsed = paymentSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  try {
    const payment = await deliveryService.recordPayment(
      (req.params.id as string),
      parsed.data.amount,
      parsed.data.method,
      req.user!.id
    );
    res.status(201).json(payment);
  } catch (err) {
    handleServiceError(err, res);
  }
});

const resolveExistingSchema = z.object({
  customerId: z.string(),
  locationId: z.string(),
});
const resolveNewSchema = z.object({
  newCustomer: z.object({
    name: z.string().min(1),
    phone: z.string().optional(),
    locationName: z.string().optional(),
  }),
});

router.post("/:id/resolve", authenticate, requireRole("OWNER"), async (req, res) => {
  const asExisting = resolveExistingSchema.safeParse(req.body);
  const asNew = resolveNewSchema.safeParse(req.body);

  try {
    if (asExisting.success) {
      const delivery = await deliveryService.resolveWithExistingLocation({
        deliveryId: (req.params.id as string),
        resolvedById: req.user!.id,
        customerId: asExisting.data.customerId,
        locationId: asExisting.data.locationId,
      });
      res.json(delivery);
      return;
    }
    if (asNew.success) {
      const delivery = await deliveryService.resolveWithNewCustomer({
        deliveryId: (req.params.id as string),
        resolvedById: req.user!.id,
        customerName: asNew.data.newCustomer.name,
        customerPhone: asNew.data.newCustomer.phone,
        locationName: asNew.data.newCustomer.locationName,
      });
      res.json(delivery);
      return;
    }
    res.status(400).json({ error: "expected { customerId, locationId } or { newCustomer }" });
  } catch (err) {
    handleServiceError(err, res);
  }
});

export default router;
