export type Role = "SHIPPER" | "OWNER";
export type DeliveryStatus = "MATCHED" | "PENDING_REVIEW";
export type PaymentMethod = "CASH" | "TRANSFER" | "OTHER";

export interface User {
  id: string;
  email: string;
  passwordHash: string;
  name: string;
  role: Role;
  createdAt: Date;
}

export interface Customer {
  id: string;
  name: string;
  phone: string | null;
  notes: string | null;
  createdAt: Date;
  updatedAt: Date;
}

export interface Location {
  id: string;
  customerId: string;
  name: string | null;
  address: string | null;
  latitude: number;
  longitude: number;
  createdAt: Date;
  updatedAt: Date;
}

export interface MatchCandidateRecord {
  customerId: string;
  customerName: string;
  locationId: string;
  locationName: string | null;
  distanceMeters: number;
  nameScore: number;
}

export interface Delivery {
  id: string;
  shipperId: string;
  customerId: string | null;
  locationId: string | null;
  status: DeliveryStatus;
  photoUrl: string;
  capturedLatitude: number;
  capturedLongitude: number;
  capturedAt: Date;
  weightKg: number;
  nameHint: string | null;
  addressHint: string | null;
  matchCandidates: MatchCandidateRecord[] | null;
  resolvedById: string | null;
  resolvedAt: Date | null;
  createdAt: Date;
  updatedAt: Date;
}

export interface Payment {
  id: string;
  deliveryId: string;
  amount: number;
  method: PaymentMethod;
  collectedAt: Date;
  createdAt: Date;
}

export interface Schedule {
  id: string;
  customerId: string;
  locationId: string | null;
  frequencyDays: number;
  notes: string | null;
  lastDeliveredAt: Date | null;
  nextExpectedAt: Date | null;
  createdAt: Date;
  updatedAt: Date;
}
