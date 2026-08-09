import { randomUUID } from "crypto";
import {
  CreateDeliveryInput,
  DeliveryRepository,
  NewCustomerInput,
  NewLocationInput,
  RecordPaymentInput,
} from "../domain/repository";
import { Customer, Delivery, DeliveryStatus, Location, Payment, Schedule } from "../domain/types";
import { KnownLocation } from "../services/matching";

/**
 * In-memory implementation of DeliveryRepository, used by the delivery-flow
 * test suite so the core capture -> match -> review -> resolve flow can be
 * exercised without a live database.
 */
export class InMemoryRepository implements DeliveryRepository {
  customers = new Map<string, Customer>();
  locations = new Map<string, Location>();
  deliveries = new Map<string, Delivery>();
  payments = new Map<string, Payment>();
  schedules = new Map<string, Schedule>();

  async listKnownLocations(): Promise<KnownLocation[]> {
    return [...this.locations.values()].map((loc) => {
      const customer = this.customers.get(loc.customerId);
      return {
        locationId: loc.id,
        locationName: loc.name,
        customerId: loc.customerId,
        customerName: customer?.name ?? "",
        latitude: loc.latitude,
        longitude: loc.longitude,
      };
    });
  }

  async createDelivery(
    input: CreateDeliveryInput,
    decision: { status: DeliveryStatus; customerId: string | null; locationId: string | null; candidates: unknown }
  ): Promise<Delivery> {
    const now = new Date();
    const delivery: Delivery = {
      id: randomUUID(),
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
      matchCandidates: decision.candidates as Delivery["matchCandidates"],
      resolvedById: null,
      resolvedAt: null,
      createdAt: now,
      updatedAt: now,
    };
    this.deliveries.set(delivery.id, delivery);
    return delivery;
  }

  async getDelivery(id: string): Promise<Delivery | null> {
    return this.deliveries.get(id) ?? null;
  }

  async getCustomer(id: string): Promise<Customer | null> {
    return this.customers.get(id) ?? null;
  }

  async getLocation(id: string): Promise<Location | null> {
    return this.locations.get(id) ?? null;
  }

  async createCustomer(input: NewCustomerInput): Promise<Customer> {
    const now = new Date();
    const customer: Customer = {
      id: randomUUID(),
      name: input.name,
      phone: input.phone ?? null,
      notes: input.notes ?? null,
      createdAt: now,
      updatedAt: now,
    };
    this.customers.set(customer.id, customer);
    return customer;
  }

  async createLocation(input: NewLocationInput): Promise<Location> {
    const now = new Date();
    const location: Location = {
      id: randomUUID(),
      customerId: input.customerId,
      name: input.name ?? null,
      address: input.address ?? null,
      latitude: input.latitude,
      longitude: input.longitude,
      createdAt: now,
      updatedAt: now,
    };
    this.locations.set(location.id, location);
    return location;
  }

  async resolveDelivery(
    deliveryId: string,
    resolution: { customerId: string; locationId: string; resolvedById: string }
  ): Promise<Delivery> {
    const existing = this.deliveries.get(deliveryId);
    if (!existing) throw new Error("delivery not found");
    const updated: Delivery = {
      ...existing,
      status: "MATCHED",
      customerId: resolution.customerId,
      locationId: resolution.locationId,
      resolvedById: resolution.resolvedById,
      resolvedAt: new Date(),
      updatedAt: new Date(),
    };
    this.deliveries.set(deliveryId, updated);
    return updated;
  }

  async createPayment(input: RecordPaymentInput): Promise<Payment> {
    const now = new Date();
    const payment: Payment = {
      id: randomUUID(),
      deliveryId: input.deliveryId,
      amount: input.amount,
      method: input.method,
      collectedAt: input.collectedAt ?? now,
      createdAt: now,
    };
    this.payments.set(payment.id, payment);
    return payment;
  }

  async touchScheduleAfterDelivery(customerId: string, locationId: string, deliveredAt: Date): Promise<void> {
    const schedule = [...this.schedules.values()].find(
      (s) => s.customerId === customerId && (s.locationId === null || s.locationId === locationId)
    );
    if (!schedule) return;

    const nextExpectedAt = new Date(deliveredAt.getTime() + schedule.frequencyDays * 24 * 60 * 60 * 1000);
    this.schedules.set(schedule.id, {
      ...schedule,
      lastDeliveredAt: deliveredAt,
      nextExpectedAt,
      updatedAt: new Date(),
    });
  }
}
