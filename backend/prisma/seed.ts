import { PrismaClient } from "@prisma/client";
import bcrypt from "bcryptjs";

const prisma = new PrismaClient();

async function main() {
  const passwordHash = await bcrypt.hash("password123", 10);

  const owner = await prisma.user.upsert({
    where: { email: "owner@freshnoodle.test" },
    update: {},
    create: { email: "owner@freshnoodle.test", passwordHash, name: "Owner Nguyen", role: "OWNER" },
  });

  const shipper = await prisma.user.upsert({
    where: { email: "shipper@freshnoodle.test" },
    update: {},
    create: { email: "shipper@freshnoodle.test", passwordHash, name: "Shipper Tran", role: "SHIPPER" },
  });

  const customer = await prisma.customer.upsert({
    where: { id: "seed-customer-1" },
    update: {},
    create: {
      id: "seed-customer-1",
      name: "Pho Hanh Noodle Shop",
      phone: "+84 90 123 4567",
    },
  });

  const location = await prisma.location.upsert({
    where: { id: "seed-location-1" },
    update: {},
    create: {
      id: "seed-location-1",
      customerId: customer.id,
      name: "District 1 Branch",
      address: "12 Nguyen Hue, District 1, Ho Chi Minh City",
      latitude: 10.7769,
      longitude: 106.7009,
    },
  });

  await prisma.schedule.upsert({
    where: { id: "seed-schedule-1" },
    update: {},
    create: {
      id: "seed-schedule-1",
      customerId: customer.id,
      locationId: location.id,
      frequencyDays: 7,
      notes: "Weekly Monday drop-off",
    },
  });

  console.log("Seeded:", { owner: owner.email, shipper: shipper.email, customer: customer.name });
}

main()
  .catch((err) => {
    console.error(err);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
