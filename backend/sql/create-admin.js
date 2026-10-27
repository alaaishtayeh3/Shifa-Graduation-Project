// Creates (or promotes) a platform admin.
// Usage: npm run create-admin -- "Full Name" admin@example.com 'a-strong-password'
require('dotenv').config();
const bcrypt = require('bcryptjs');
const pool = require('../src/config/db');

async function main() {
  const [name, email, password] = process.argv.slice(2);
  if (!name || !email || !password || password.length < 8) {
    throw new Error('Usage: npm run create-admin -- "Full Name" email password(8+ chars)');
  }

  const hash = await bcrypt.hash(password, 10);
  await pool.query(
    `INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, 'platform_admin')
     ON DUPLICATE KEY UPDATE role = 'platform_admin', password_hash = VALUES(password_hash)`,
    [name, email, hash],
  );
  console.log(`platform admin ready: ${email}`);
}

main()
  .catch((err) => {
    console.error(err.message);
    process.exitCode = 1;
  })
  .finally(() => pool.end());
