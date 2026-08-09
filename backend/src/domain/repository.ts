import { Customer, Delivery, DeliveryStatus, Location, Payment, PaymentMethod } from "./types";
import { KnownLocation } from "../services/matching";

export interface CreateDeliveryInput {
  shipperId: string;
  photoUrl: string;
  capturedLatitude: number;
  capturedLongitude: number;
  capturedAt: Date;
  weightKg: number;
  nameHint?: string | null;
  addressHint?: string | null;
}

export interface NewCustomerInput {
  name: string;
  phone?: string | null;
  notes?: string | null;
}

export interface NewLocationInput {
  customerId: string;
  name?: string | null;
  address?: string | null;
  latitude: number;
  longitude: number;
}

export interface RecordPaymentInput {
  deliveryId: string;
  amount: number;
  method: PaymentMethod;
  collectedAt?: Date;
}

/**
 * Persistence port for the core delivery-capture flow: matching, the review
 * queue, payments, and schedule tracking. Implemented by `PrismaRepository`
 * for the real app and by `InMemoryRepository` for tests, so the flow's
 * business logic (`DeliveryService`) can be exercised without a live database.
 */
export interface DeliveryRepository {
  listKnownLocations(): Promise<KnownLocation[]>;

  createDelivery(
    input: CreateDeliveryInput,
    decision: { status: DeliveryStatus; customerId: string | null; locationId: string | null; candidates: unknown }
  ): Promise<Delivery>;

  getDelivery(id: string): Promise<Delivery | null>;

  getCustomer(id: string): Promise<Customer | null>;
  getLocation(id: string): Promise<Location | null>;

  createCustomer(input: NewCustomerInput): Promise<Customer>;
  createLocation(input: NewLocationInput): Promise<Location>;

  /** Link a pending-review delivery to a customer/location and mark it matched. */
  resolveDelivery(
    deliveryId: string,
    resolution: { customerId: string; locationId: string; resolvedById: string }
  ): Promise<Delivery>;

  createPayment(input: RecordPaymentInput): Promise<Payment>;

  /** Touch the schedule (if any) covering this customer/location after a matched delivery. */
  touchScheduleAfterDelivery(customerId: string, locationId: string, deliveredAt: Date): Promise<void>;
}
