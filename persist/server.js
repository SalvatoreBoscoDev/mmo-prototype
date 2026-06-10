// Tiny persistence API between the zone server and PostgreSQL.
// GET  /player/:name  -> { name, x, y, z } or 404
// POST /player        -> upsert { name, x, y, z }
const express = require("express");
const { Pool } = require("pg");

const pool = new Pool({
  host: process.env.DB_HOST || "db",
  database: process.env.DB_NAME || "mmo",
  user: process.env.DB_USER || "mmo",
  password: process.env.DB_PASSWORD,
});

const app = express();
app.use(express.json());

async function init() {
  await pool.query(`CREATE TABLE IF NOT EXISTS players (
    name TEXT PRIMARY KEY,
    x REAL NOT NULL, y REAL NOT NULL, z REAL NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
  )`);
}

app.get("/player/:name", async (req, res) => {
  try {
    const r = await pool.query("SELECT name, x, y, z FROM players WHERE name = $1", [req.params.name]);
    if (r.rows.length === 0) return res.status(404).json({ error: "not found" });
    res.json(r.rows[0]);
  } catch (e) {
    console.error(e);
    res.status(500).json({ error: "db error" });
  }
});

app.post("/player", async (req, res) => {
  const { name, x, y, z } = req.body || {};
  if (typeof name !== "string" || name.length === 0 || name.length > 20 ||
      ![x, y, z].every(Number.isFinite)) {
    return res.status(400).json({ error: "bad payload" });
  }
  try {
    await pool.query(
      `INSERT INTO players (name, x, y, z, updated_at) VALUES ($1, $2, $3, $4, now())
       ON CONFLICT (name) DO UPDATE SET x = $2, y = $3, z = $4, updated_at = now()`,
      [name, x, y, z]);
    res.json({ ok: true });
  } catch (e) {
    console.error(e);
    res.status(500).json({ error: "db error" });
  }
});

const PORT = 8080;
init().then(() => {
  app.listen(PORT, () => console.log(`[persist] listening on ${PORT}`));
}).catch((e) => { console.error("init failed:", e); process.exit(1); });
