import { DeliveryRepository, CreateDeliveryInput } from "../domain/repository";
import { Delivery, Payment, PaymentMethod } from "../domain/types";
import { decideMatch } from "./matching";

export class ValidationError extends Error {}
export class NotFoundError extends Error {}
export class ConflictError extends Error {}
export class AuthorizationError extends Error {}

export interface ResolveWithExistingInput {
  deliveryId: string;
  resolvedById: string;
  customerId: string;
  locationId: string;
}

export interface ResolveWithNewCustomerInput {
  deliveryId: string;
  resolvedById: string;
  customerName: string;
  customerPhone?: string | null;
  locationName?: string | null;
}

/**
 * The core shipper-facing delivery flow: capture -> match-or-queue-for-review
 * -> (eventually) resolve -> payment -> schedule tracking. Depends only on the
 * `DeliveryRepository` port, so it can run against a real database or an
 * in-memory test double.
 */
export class DeliveryService {
  constructor(private readonly repo: DeliveryRepository) {}

  async captureDelivery(input: CreateDeliveryInput): Promise<Delivery> {
    if (input.weightKg <= 0) {
      throw new ValidationError("weightKg must be greater than zero");
    }
    if (Math.abs(input.capturedLatitude) > 90 || Math.abs(input.capturedLongitude) > 180) {
      throw new ValidationError("captured coordinates out of range");
    }

    const knownLocations = await this.repo.listKnownLocations();
    const decision = decideMatch(
      { latitude: input.capturedLatitude, longitude: input.capturedLongitude },
      { nameHint: input.nameHint, addressHint: input.addressHint },
      knownLocations
    );

    const delivery = await this.repo.createDelivery(input, decision);

    if (decision.status === "MATCHED" && decision.customerId && decision.locationId) {
      await this.repo.touchScheduleAfterDelivery(decision.customerId, decision.locationId, input.capturedAt);
    }

    return delivery;
  }

  async resolveWithExistingLocation(input: ResolveWithExistingInput): Promise<Delivery> {
    const delivery = await this.repo.getDelivery(input.deliveryId);
    if (!delivery) throw new NotFoundError("delivery not found");
    if (delivery.status === "MATCHED") throw new ConflictError("delivery is already resolved");

    const location = await this.repo.getLocation(input.locationId);
    if (!location || location.customerId !== input.customerId) {
      throw new ValidationError("location does not belong to the given customer");
    }

    const resolved = await this.repo.resolveDelivery(input.deliveryId, {
      customerId: input.customerId,
      locationId: input.locationId,
      resolvedById: input.resolvedById,
    });

    await this.repo.touchScheduleAfterDelivery(input.customerId, input.locationId, delivery.capturedAt);

    return resolved;
  }

  async resolveWithNewCustomer(input: ResolveWithNewCustomerInput): Promise<Delivery> {
    const delivery = await this.repo.getDelivery(input.deliveryId);
    if (!delivery) throw new NotFoundError("delivery not found");
    if (delivery.status === "MATCHED") throw new ConflictError("delivery is already resolved");

    const customer = await this.repo.createCustomer({
      name: input.customerName,
      phone: input.customerPhone ?? null,
    });
    const location = await this.repo.createLocation({
      customerId: customer.id,
      name: input.locationName ?? null,
      latitude: delivery.capturedLatitude,
      longitude: delivery.capturedLongitude,
    });

    const resolved = await this.repo.resolveDelivery(input.deliveryId, {
      customerId: customer.id,
      locationId: location.id,
      resolvedById: input.resolvedById,
    });

    await this.repo.touchScheduleAfterDelivery(customer.id, location.id, delivery.capturedAt);

    return resolved;
  }

  async recordPayment(deliveryId: string, amount: number, method: PaymentMethod, requestingShipperId: string): Promise<Payment> {
    if (amount <= 0) throw new ValidationError("amount must be greater than zero");

    const delivery = await this.repo.getDelivery(deliveryId);
    if (!delivery) throw new NotFoundError("delivery not found");
    if (delivery.shipperId !== requestingShipperId) throw new AuthorizationError("not your delivery");

    return this.repo.createPayment({ deliveryId, amount, method });
  }
}
