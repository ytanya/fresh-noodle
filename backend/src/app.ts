import express, { NextFunction, Request, Response } from "express";
import cors from "cors";
import path from "path";
import authRoutes from "./routes/auth";
import deliveryRoutes from "./routes/deliveries";
import customerRoutes from "./routes/customers";
import scheduleRoutes from "./routes/schedules";
import performanceRoutes from "./routes/performance";

export function createApp() {
  const app = express();

  app.use(cors());
  app.use(express.json());
  app.use("/uploads", express.static(path.resolve(process.env.UPLOAD_DIR ?? "uploads")));

  app.get("/health", (_req, res) => res.json({ ok: true }));

  app.use("/auth", authRoutes);
  app.use("/deliveries", deliveryRoutes);
  app.use("/customers", customerRoutes);
  app.use("/schedules", scheduleRoutes);
  app.use("/performance", performanceRoutes);

  app.use((err: Error, _req: Request, res: Response, _next: NextFunction) => {
    console.error(err);
    res.status(500).json({ error: "internal server error" });
  });

  return app;
}
