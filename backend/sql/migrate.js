// Applies sql/schema.sql, then adds any columns introduced after a table was first
// created. Safe to re-run.
// Usage: npm run migrate
require('dotenv').config();
const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');
const { sslOption } = require('../src/config/dbSsl');

const DATABASE_NAME = process.env.DB_NAME || 'shifa';
if (!/^[A-Za-z0-9_]+$/.test(DATABASE_NAME)) {
  throw new Error('DB_NAME must contain only letters, numbers and underscores');
}

// [table, column, definition]. MySQL has no ADD COLUMN IF NOT EXISTS, so each one
// is checked against information_schema first.
const COLUMNS = [
  ['users', 'phone', 'VARCHAR(30) NULL'],
  ['users', 'date_of_birth', 'DATE NULL'],
  ['users', 'avatar_url', 'VARCHAR(2048) NULL'],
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
  // Set by the platform administrator. A deleted account is scrubbed, not removed,
  // so that past orders stay complete.
  ['users', 'suspended_at', 'TIMESTAMP NULL'],
  ['users', 'deleted_at', 'TIMESTAMP NULL'],
  ['pharmacies', 'suspended_at', 'TIMESTAMP NULL'],
  ['pharmacies', 'license_number', 'VARCHAR(60) NULL'],
  ['orders', 'cancel_reason', 'VARCHAR(255) NULL'],
  // Raised to sign the account out on every device (see services/tokens.js).
  ['users', 'token_version', 'INT NOT NULL DEFAULT 0'],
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

async function ensureUniquePharmacyManager(conn) {
  const [index] = await conn.query(
    `SELECT 1 FROM information_schema.STATISTICS
      WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'pharmacies'
        AND INDEX_NAME = 'uq_pharmacies_admin_user'`,
  );
  if (index.length) return;

  const [duplicates] = await conn.query(
    `SELECT admin_user_id FROM pharmacies WHERE admin_user_id IS NOT NULL
      GROUP BY admin_user_id HAVING COUNT(*) > 1 LIMIT 1`,
  );
  if (duplicates.length) {
    throw new Error(
      'Cannot enforce one pharmacy per manager: duplicate admin_user_id assignments exist. Resolve them before migrating.',
    );
  }
  await conn.query('ALTER TABLE pharmacies ADD UNIQUE KEY uq_pharmacies_admin_user (admin_user_id)');
  console.log('added unique pharmacy manager index');
}

async function applyMigrations(conn) {
  const schema = fs.readFileSync(path.join(__dirname, 'schema.sql'), 'utf8');
  const schemaHeader =
    /^CREATE DATABASE IF NOT EXISTS shifa CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;\r?\nUSE shifa;/;
  if (!schemaHeader.test(schema)) {
    throw new Error('Unexpected schema.sql header; refusing to apply migrations');
  }
  await conn.query(
    schema.replace(
      schemaHeader,
      `CREATE DATABASE IF NOT EXISTS \`${DATABASE_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;\nUSE \`${DATABASE_NAME}\`;`,
    ),
  );

  for (const [table, column, definition] of COLUMNS) {
    await ensureColumn(conn, table, column, definition);
  }
  await ensureUniquePharmacyManager(conn);
  await conn.query(
    `INSERT IGNORE INTO user_notification_preferences (user_id)
     SELECT id FROM users`,
  );

  const [rows] = await conn.query(`SHOW TABLES FROM \`${DATABASE_NAME}\``);
  console.log('tables:', rows.map((r) => Object.values(r)[0]).join(', '));
}

async function main() {
  const conn = await mysql.createConnection({
    host: process.env.DB_HOST,
    port: process.env.DB_PORT,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    ssl: sslOption(),
    multipleStatements: true,
  });
  try {
    await applyMigrations(conn);
  } finally {
    await conn.end();
  }
}

main().catch((err) => {
  console.error(err.message);
  process.exitCode = 1;
});
