const os = require("node:os");
const express = require("express");
const { MongoClient } = require("mongodb");

const port = process.env.PORT || 3000;
const mongoUrl = process.env.MONGO_URL || "mongodb://localhost:27017";

const client = new MongoClient(mongoUrl, { serverSelectionTimeoutMS: 3000 });
const db = client.db("fruitsdb");
const app = express();

app.get("/", async (req, res) => {
  const apples = await db.collection("fruits").findOne({ name: "apples" });
  if (!apples) {
    return res.status(404).send("No apples in the DB");
  }
  res.send(`<!DOCTYPE html>
<html lang="en">
  <head><meta charset="utf-8"><title>Hello World</title></head>
  <body>
    <h1>Hello World 🍎</h1>
    <p>Number of apples: <strong id="apples">${apples.qty}</strong></p>
    <p>Served by container: ${os.hostname()}</p>
  </body>
</html>`);
});

app.get("/health", async (req, res) => {
  await db.command({ ping: 1 });
  res.json({ status: "ok" });
});

app.use((err, req, res, next) => {
  console.error(err.message);
  res.status(503).send("Database is unavailable");
});

async function start() {
  await client.connect();
  const server = app.listen(port, () => console.log(`Listening on port ${port}`));

  process.on("SIGTERM", () => {
    server.close(async () => {
      await client.close();
      process.exit(0);
    });
  });
}

start().catch((err) => {
  console.error("Startup failed:", err.message);
  process.exit(1);
});
