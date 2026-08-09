import { InMemoryRepository } from "../src/repositories/inMemoryRepository";
import {
  AuthorizationError,
  ConflictError,
  DeliveryService,
  NotFoundError,
  ValidationError,
} from "../src/services/deliveryService";
import { Schedule } from "../src/domain/types";
import { randomUUID } from "crypto";

const SHIPPER_ID = "shipper-1";
const OWNER_ID = "owner-1";

function baseCaptureInput(overrides: Partial<Parameters<DeliveryService["captureDelivery"]>[0]> = {}) {
  return {
    shipperId: SHIPPER_ID,
    photoUrl: "/uploads/photo.jpg",
    capturedLatitude: 21.0285,
    capturedLongitude: 105.8542,
    capturedAt: new Date("2026-08-08T09:00:00Z"),
    weightKg: 12.5,
    ...overrides,
  };
}

describe("DeliveryService core delivery flow", () => {
  let repo: InMemoryRepository;
  let service: DeliveryService;

  beforeEach(() => {
    repo = new InMemoryRepository();
    service = new DeliveryService(repo);
  });

  it("auto-matches a delivery captured near a known location and marks it MATCHED", async () => {
    const customer = await repo.createCustomer({ name: "Noodle House Co" });
    const location = await repo.createLocation({
      customerId: customer.id,
      name: "Noodle House - District 1",
      latitude: 21.0285,
      longitude: 105.8542,
    });

    const delivery = await service.captureDelivery(baseCaptureInput());

    expect(delivery.status).toBe("MATCHED");
    expect(delivery.customerId).toBe(customer.id);
    expect(delivery.locationId).toBe(location.id);
    expect(delivery.weightKg).toBe(12.5);
  });

  it("sends an unrecognized delivery location to the review queue instead of silently filing it", async () => {
    // A known location exists, but far from where this delivery was captured.
    const customer = await repo.createCustomer({ name: "Noodle House Co" });
    await repo.createLocation({
      customerId: customer.id,
      name: "Noodle House - District 1",
      latitude: 22.0, // ~100km+ away
      longitude: 106.0,
    });

    const delivery = await service.captureDelivery(baseCaptureInput());

    expect(delivery.status).toBe("PENDING_REVIEW");
    expect(delivery.customerId).toBeNull();
    expect(delivery.locationId).toBeNull();
    expect(delivery.matchCandidates).toEqual([]);
  });

  it("surfaces nearby candidates on a review-queue delivery for the owner to choose from", async () => {
    const customer = await repo.createCustomer({ name: "Noodle House Co" });
    const location = await repo.createLocation({
      customerId: customer.id,
      name: "Noodle House - District 1",
      latitude: 21.0295, // ~200m away: outside auto-match, inside review-candidate radius
      longitude: 105.8542,
    });

    const delivery = await service.captureDelivery(baseCaptureInput());

    expect(delivery.status).toBe("PENDING_REVIEW");
    expect(delivery.matchCandidates).not.toBeNull();
    expect(delivery.matchCandidates![0].locationId).toBe(location.id);
  });

  it("lets an owner resolve a review-queue item by linking to an existing customer/location", async () => {
    const customer = await repo.createCustomer({ name: "Noodle House Co" });
    const location = await repo.createLocation({
      customerId: customer.id,
      name: "Noodle House - District 3",
      latitude: 25.0, // far away, so capture goes to review queue
      longitude: 105.0,
    });

    const delivery = await service.captureDelivery(baseCaptureInput());
    expect(delivery.status).toBe("PENDING_REVIEW");

    const resolved = await service.resolveWithExistingLocation({
      deliveryId: delivery.id,
      resolvedById: OWNER_ID,
      customerId: customer.id,
      locationId: location.id,
    });

    expect(resolved.status).toBe("MATCHED");
    expect(resolved.customerId).toBe(customer.id);
    expect(resolved.locationId).toBe(location.id);
    expect(resolved.resolvedById).toBe(OWNER_ID);
    expect(resolved.resolvedAt).not.toBeNull();
  });

  it("rejects linking to a location that does not belong to the given customer", async () => {
    const customerA = await repo.createCustomer({ name: "Customer A" });
    const customerB = await repo.createCustomer({ name: "Customer B" });
    const locationOfB = await repo.createLocation({
      customerId: customerB.id,
      latitude: 25.0,
      longitude: 105.0,
    });

    const delivery = await service.captureDelivery(baseCaptureInput());

    await expect(
      service.resolveWithExistingLocation({
        deliveryId: delivery.id,
        resolvedById: OWNER_ID,
        customerId: customerA.id,
        locationId: locationOfB.id,
      })
    ).rejects.toBeInstanceOf(ValidationError);
  });

  it("lets an owner resolve a review-queue item by creating a brand new customer at the captured coordinates", async () => {
    const delivery = await service.captureDelivery(baseCaptureInput());
    expect(delivery.status).toBe("PENDING_REVIEW");

    const resolved = await service.resolveWithNewCustomer({
      deliveryId: delivery.id,
      resolvedById: OWNER_ID,
      customerName: "Brand New Noodle Shop",
      locationName: "Main Branch",
    });

    expect(resolved.status).toBe("MATCHED");
    const newCustomer = await repo.getCustomer(resolved.customerId!);
    const newLocation = await repo.getLocation(resolved.locationId!);
    expect(newCustomer?.name).toBe("Brand New Noodle Shop");
    expect(newLocation?.latitude).toBe(delivery.capturedLatitude);
    expect(newLocation?.longitude).toBe(delivery.capturedLongitude);

    // A later delivery at the same spot should now auto-match the newly created location.
    const secondDelivery = await service.captureDelivery(baseCaptureInput({ capturedAt: new Date() }));
    expect(secondDelivery.status).toBe("MATCHED");
    expect(secondDelivery.customerId).toBe(resolved.customerId);
  });

  it("refuses to resolve a delivery that is already matched", async () => {
    const customer = await repo.createCustomer({ name: "Noodle House Co" });
    const location = await repo.createLocation({
      customerId: customer.id,
      latitude: 21.0285,
      longitude: 105.8542,
    });
    const delivery = await service.captureDelivery(baseCaptureInput());
    expect(delivery.status).toBe("MATCHED");

    await expect(
      service.resolveWithExistingLocation({
        deliveryId: delivery.id,
        resolvedById: OWNER_ID,
        customerId: customer.id,
        locationId: location.id,
      })
    ).rejects.toBeInstanceOf(ConflictError);
  });

  it("throws NotFoundError when resolving a delivery id that does not exist", async () => {
    await expect(
      service.resolveWithNewCustomer({
        deliveryId: randomUUID(),
        resolvedById: OWNER_ID,
        customerName: "Whoever",
      })
    ).rejects.toBeInstanceOf(NotFoundError);
  });

  it("rejects a non-positive delivered weight", async () => {
    await expect(service.captureDelivery(baseCaptureInput({ weightKg: 0 }))).rejects.toBeInstanceOf(ValidationError);
  });

  it("rejects out-of-range GPS coordinates", async () => {
    await expect(
      service.captureDelivery(baseCaptureInput({ capturedLatitude: 200 }))
    ).rejects.toBeInstanceOf(ValidationError);
  });

  it("records a payment collected against a delivery", async () => {
    await repo.createCustomer({ name: "Noodle House Co" }).then((c) =>
      repo.createLocation({ customerId: c.id, latitude: 21.0285, longitude: 105.8542 })
    );
    const delivery = await service.captureDelivery(baseCaptureInput());

    const payment = await service.recordPayment(delivery.id, 150000, "CASH", SHIPPER_ID);

    expect(payment.deliveryId).toBe(delivery.id);
    expect(payment.amount).toBe(150000);
    expect(payment.method).toBe("CASH");
  });

  it("rejects a non-positive payment amount", async () => {
    const delivery = await service.captureDelivery(baseCaptureInput());
    await expect(service.recordPayment(delivery.id, 0, "CASH", SHIPPER_ID)).rejects.toBeInstanceOf(ValidationError);
  });

  it("rejects recording a payment against another shipper's delivery", async () => {
    const delivery = await service.captureDelivery(baseCaptureInput());
    await expect(
      service.recordPayment(delivery.id, 150000, "CASH", "shipper-2")
    ).rejects.toBeInstanceOf(AuthorizationError);
  });

  it("supports a shipper making multiple deliveries in one day to different stores and customers", async () => {
    const customerA = await repo.createCustomer({ name: "Store A" });
    await repo.createLocation({ customerId: customerA.id, latitude: 21.0285, longitude: 105.8542 });
    const customerB = await repo.createCustomer({ name: "Store B" });
    await repo.createLocation({ customerId: customerB.id, latitude: 21.03, longitude: 105.86 });

    const morning = await service.captureDelivery(
      baseCaptureInput({ capturedAt: new Date("2026-08-08T08:00:00Z"), weightKg: 10 })
    );
    const afternoon = await service.captureDelivery(
      baseCaptureInput({
        capturedAt: new Date("2026-08-08T14:00:00Z"),
        capturedLatitude: 21.03,
        capturedLongitude: 105.86,
        weightKg: 8,
      })
    );

    expect(morning.status).toBe("MATCHED");
    expect(afternoon.status).toBe("MATCHED");
    expect(morning.customerId).toBe(customerA.id);
    expect(afternoon.customerId).toBe(customerB.id);
    expect(morning.id).not.toBe(afternoon.id);
  });

  it("updates the matching schedule's lastDeliveredAt/nextExpectedAt after a matched delivery", async () => {
    const customer = await repo.createCustomer({ name: "Noodle House Co" });
    const location = await repo.createLocation({
      customerId: customer.id,
      latitude: 21.0285,
      longitude: 105.8542,
    });
    const schedule: Schedule = {
      id: randomUUID(),
      customerId: customer.id,
      locationId: location.id,
      frequencyDays: 7,
      notes: null,
      lastDeliveredAt: null,
      nextExpectedAt: null,
      createdAt: new Date(),
      updatedAt: new Date(),
    };
    repo.schedules.set(schedule.id, schedule);

    const deliveredAt = new Date("2026-08-08T09:00:00Z");
    await service.captureDelivery(baseCaptureInput({ capturedAt: deliveredAt }));

    const updated = repo.schedules.get(schedule.id)!;
    expect(updated.lastDeliveredAt).toEqual(deliveredAt);
    expect(updated.nextExpectedAt).toEqual(new Date(deliveredAt.getTime() + 7 * 24 * 60 * 60 * 1000));
  });
});
