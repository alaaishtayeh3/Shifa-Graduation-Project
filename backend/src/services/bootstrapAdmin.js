const bcrypt = require('bcryptjs');
const pool = require('../config/db');

// A host without a terminal (Render's free plan) cannot run `npm run create-admin`, so the
// first platform admin can come from three settings instead: ADMIN_EMAIL, ADMIN_PASSWORD and
// ADMIN_NAME (optional). It runs at start-up and only creates a missing account: an existing
// one is never changed. Remove the settings once the admin can sign in.
async function run() {
  const email = (process.env.ADMIN_EMAIL || '').trim().toLowerCase();
  const password = process.env.ADMIN_PASSWORD || '';
  if (!email && !password) return;
  if (!email || password.length < 8 || !email.includes('@')) {
    console.error('Admin setup skipped: set ADMIN_EMAIL and an ADMIN_PASSWORD of 8 or more characters.');
    return;
  }
  const [rows] = await pool.query('SELECT id FROM users WHERE email = ?', [email]);
  if (rows.length) {
    console.log(`Admin setup: ${email} already exists and was left unchanged. You can remove ADMIN_EMAIL and ADMIN_PASSWORD now.`);
    return;
  }
  const name = (process.env.ADMIN_NAME || '').trim() || 'Shifa admin';
  const hash = await bcrypt.hash(password, 10);
  await pool.query(
    "INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, 'platform_admin')",
    [name, email, hash],
  );
  console.log(`Admin setup: created the platform admin ${email}.`);
}

module.exports = { run };
