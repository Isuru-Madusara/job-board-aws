const express = require("express");
const mysql = require("mysql2/promise");
const client = require("prom-client");

const app = express();
app.use(express.json());
client.collectDefaultMetrics();
const requests = new client.Counter({
  name: "http_requests_total",
  help: "Number of API requests",
  labelNames: ["method", "status"],
});

app.use("/api", (req, res, next) => {
  res.on("finish", () => requests.inc({ method: req.method, status: res.statusCode }));
  next();
});

app.get("/metrics", async (req, res) => {
  res.set("Content-Type", client.register.contentType);
  res.send(await client.register.metrics());
});

const db = mysql.createPool({
  host: process.env.DB_HOST,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  database: process.env.DB_NAME,
  connectionLimit: 5,
    ...(process.env.DB_TLS === "true"
    ? { ssl: "Amazon RDS" }
    : { allowPublicKeyRetrieval: true }),
});

app.get("/health", (req, res) => {
  res.json({ status: "ok" });
});

app.get("/api/jobs", async (req, res) => {
  const search = `%${req.query.q ?? ""}%`;
  const [rows] = await db.execute(
    `SELECT jobs.id, title, company, location, COUNT(applications.id) AS applicants
     FROM jobs LEFT JOIN applications ON applications.job_id = jobs.id
     WHERE title LIKE ? OR company LIKE ? OR location LIKE ?
     GROUP BY jobs.id
     ORDER BY jobs.id DESC`,
    [search, search, search]
  );
  res.json(rows);
});

app.post("/api/jobs", async (req, res) => {
  const { title, company, location } = req.body ?? {};
  if (!title || !company || !location) {
    return res.status(400).json({ error: "title, company and location are required" });
  }
  const [result] = await db.execute(
    "INSERT INTO jobs (title, company, location) VALUES (?, ?, ?)",
    [title, company, location]
  );
  res.status(201).json({ id: result.insertId });
});

app.post("/api/jobs/:id/apply", async (req, res) => {
  const { name, email } = req.body ?? {};
  if (!name || !email) {
    return res.status(400).json({ error: "name and email are required" });
  }
  const [jobs] = await db.execute("SELECT id FROM jobs WHERE id = ?", [req.params.id]);
  if (jobs.length === 0) return res.status(404).json({ error: "job not found" });
  await db.execute(
    "INSERT INTO applications (job_id, name, email) VALUES (?, ?, ?)",
    [jobs[0].id, name, email]
  );
  res.status(201).json({ message: "application saved" });
});

app.get("/api/error", (req, res) => {
  res.status(500).json({ error: "test error" });
});

async function createTables() {
  while (true) {
    try {
      await db.query(`CREATE TABLE IF NOT EXISTS jobs (
        id INT AUTO_INCREMENT PRIMARY KEY,
        title VARCHAR(100) NOT NULL,
        company VARCHAR(100) NOT NULL,
        location VARCHAR(100) NOT NULL
      )`);
      await db.query(`CREATE TABLE IF NOT EXISTS applications (
        id INT AUTO_INCREMENT PRIMARY KEY,
        job_id INT NOT NULL,
        name VARCHAR(100) NOT NULL,
        email VARCHAR(255) NOT NULL,
        FOREIGN KEY (job_id) REFERENCES jobs(id)
      )`);
      console.log("Database ready");
      return;
    } catch (err) {
      console.log("Waiting for database:", err.code);
      await new Promise((resolve) => setTimeout(resolve, 3000));
    }
  }
}

app.listen(4000, () => console.log("API running on port 4000"));
createTables();