import { Prisma, PrismaClient } from "@prisma/client";
import {
  CreateDeliveryInput,
  DeliveryRepository,
  NewCustomerInput,
  NewLocationInput,
  RecordPaymentInput,
} from "../domain/repository";
import { Customer, Delivery, DeliveryStatus, Location, Payment } from "../domain/types";
import { KnownLocation } from "../services/matching";

/** Real DeliveryRepository backed by Postgres via Prisma. Used by the Express app. */
export class PrismaRepository implements DeliveryRepository {
  constructor(private readonly prisma: PrismaClient) {}

  async listKnownLocations(): Promise<KnownLocation[]> {
    const locations = await this.prisma.location.findMany({ include: { customer: true } });
    return locations.map((loc) => ({
      locationId: loc.id,
      locationName: loc.name,
      customerId: loc.customerId,
      customerName: loc.customer.name,
      latitude: loc.latitude,
      longitude: loc.longitude,
    }));
  }

  async createDelivery(
    input: CreateDeliveryInput,
    decision: { status: DeliveryStatus; customerId: string | null; locationId: string | null; candidates: unknown }
  ): Promise<Delivery> {
    const created = await this.prisma.delivery.create({
      data: {
        shipperId: input.shipperId,
        customerId: decision.customerId,
        locationId: decision.locationId,
        status: decision.status,
        photoUrl: input.photoUrl,
        capturedLatitude: input.capturedLatitude,
        capturedLongitude: input.capturedLongitude,
        capturedAt: input.capturedAt,
        weightKg: input.weightKg,
        nameHint: input.nameHint ?? null,
        addressHint: input.addressHint ?? null,
        matchCandidates: (decision.candidates ?? []) as Prisma.InputJsonValue,
      },
    });
    return created as unknown as Delivery;
  }

  async getDelivery(id: string): Promise<Delivery | null> {
    const found = await this.prisma.delivery.findUnique({ where: { id } });
    return (found as unknown as Delivery) ?? null;
  }

  async getCustomer(id: string): Promise<Customer | null> {
    return this.prisma.customer.findUnique({ where: { id } });
  }

  async getLocation(id: string): Promise<Location | null> {
    return this.prisma.location.findUnique({ where: { id } });
  }

  async createCustomer(input: NewCustomerInput): Promise<Customer> {
    return this.prisma.customer.create({
      data: { name: input.name, phone: input.phone ?? null, notes: input.notes ?? null },
    });
  }

  async createLocation(input: NewLocationInput): Promise<Location> {
    return this.prisma.location.create({
      data: {
        customerId: input.customerId,
        name: input.name ?? null,
        address: input.address ?? null,
        latitude: input.latitude,
        longitude: input.longitude,
      },
    });
  }

  async resolveDelivery(
    deliveryId: string,
    resolution: { customerId: string; locationId: string; resolvedById: string }
  ): Promise<Delivery> {
    const updated = await this.prisma.delivery.update({
      where: { id: deliveryId },
      data: {
        status: "MATCHED",
        customerId: resolution.customerId,
        locationId: resolution.locationId,
        resolvedById: resolution.resolvedById,
        resolvedAt: new Date(),
      },
    });
    return updated as unknown as Delivery;
  }

  async createPayment(input: RecordPaymentInput): Promise<Payment> {
    return this.prisma.payment.create({
      data: {
        deliveryId: input.deliveryId,
        amount: input.amount,
        method: input.method,
        collectedAt: input.collectedAt ?? new Date(),
      },
    });
  }

  async touchScheduleAfterDelivery(customerId: string, locationId: string, deliveredAt: Date): Promise<void> {
    const schedule = await this.prisma.schedule.findFirst({
      where: {
        customerId,
        OR: [{ locationId }, { locationId: null }],
      },
    });
    if (!schedule) return;

    const nextExpectedAt = new Date(deliveredAt.getTime() + schedule.frequencyDays * 24 * 60 * 60 * 1000);
    await this.prisma.schedule.update({
      where: { id: schedule.id },
      data: { lastDeliveredAt: deliveredAt, nextExpectedAt },
    });
  }
}
