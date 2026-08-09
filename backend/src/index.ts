import "dotenv/config";
import fs from "fs";
import { createApp } from "./app";

const uploadDir = process.env.UPLOAD_DIR ?? "uploads";
fs.mkdirSync(uploadDir, { recursive: true });

const port = Number(process.env.PORT ?? 4000);
const app = createApp();

app.listen(port, () => {
  console.log(`fresh-noodle backend listening on :${port}`);
});
