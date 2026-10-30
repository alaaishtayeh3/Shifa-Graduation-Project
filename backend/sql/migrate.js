// Applies sql/schema.sql, then adds any columns introduced after a table was first
// created. Safe to re-run.
// Usage: npm run migrate
require('dotenv').config();
const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');

// [table, column, definition]. MySQL has no ADD COLUMN IF NOT EXISTS, so each one
// is checked against information_schema first.
const COLUMNS = [
  ['pharmacies', 'address', 'VARCHAR(255) NULL'],
  ['pharmacies', 'phone', 'VARCHAR(30) NULL'],
  ['pharmacies', 'latitude', 'DECIMAL(9, 6) NULL'],
  ['pharmacies', 'longitude', 'DECIMAL(9, 6) NULL'],
  ['pharmacies', 'delivery_available', 'BOOLEAN NOT NULL DEFAULT FALSE'],
  ['orders', 'delivery_area', 'VARCHAR(120) NULL'],
  ['orders', 'delivery_fee', 'DECIMAL(10, 2) NOT NULL DEFAULT 0'],
  // Stock tracking: quantity NULL means the pharmacy does not count units.
  ['pharmacy_medicines', 'quantity', 'INT NULL'],
  ['pharmacy_medicines', 'low_stock_threshold', 'INT NOT NULL DEFAULT 5'],
  ['pharmacy_medicines', 'expiry_date', 'DATE NULL'],
];

async function ensureColumn(conn, table, column, definition) {
  const [found] = await conn.query(
    `SELECT 1 FROM information_schema.COLUMNS
      WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?`,
    [table, column],
  );
  if (!found.length) {
    await conn.query(`ALTER TABLE \`${table}\` ADD COLUMN \`${column}\` ${definition}`);
    console.log(`added ${table}.${column}`);
  }
}

async function main() {
  const conn = await mysql.createConnection({
    host: process.env.DB_HOST,
    port: process.env.DB_PORT,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    multipleStatements: true,
  });
  await conn.query(fs.readFileSync(path.join(__dirname, 'schema.sql'), 'utf8'));

  for (const [table, column, definition] of COLUMNS) {
    await ensureColumn(conn, table, column, definition);
  }

  const [rows] = await conn.query('SHOW TABLES FROM shifa');
  console.log('tables:', rows.map((r) => Object.values(r)[0]).join(', '));
  await conn.end();
}

main().catch((err) => {
  console.error(err.message);
  process.exitCode = 1;
});
