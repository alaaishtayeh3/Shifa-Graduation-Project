// Platform administrator: creating, suspending, resetting and deleting accounts.
const crypto = require('crypto');
const { Router } = require('express');
const bcrypt = require('bcryptjs');

const pool = require('../../config/db');
const { record } = require('../../services/audit');
const { handle, text, positiveId, transaction } = require('../../services/http');

const router = Router();

// POST /users  { name, email, password }  -> a new patient account
router.post('/users', handle(async (req, res) => {
  const name = text(req.body?.name, 120);
  const email = text(req.body?.email, 190);
  const password = req.body?.password;
  if (!name || !email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) ||
      typeof password !== 'string' || password.length < 8) {
    return res.status(400).json({ error: 'name, a valid email and a password of at least 8 characters are required' });
  }
  const hash = await bcrypt.hash(password, 10);
  try {
    const [r] = await pool.query(
      "INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, 'patient')",
      [name, email, hash],
    );
    await record(req, { category: 'accounts', action: 'user_created', target: email });
    res.status(201).json({ id: r.insertId, name, email, role: 'patient' });
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') return res.status(409).json({ error: 'Email already registered' });
    throw err;
  }
}));

// The account an action applies to. Nobody can act on themselves or on another
// platform administrator here (remove the admin role first).
async function target(req, db = pool, { lock = false } = {}) {
  const id = positiveId(req.params.id);
  if (!id) return [400, { error: 'Invalid user id' }];
  if (id === req.user.id) return [400, { error: 'You cannot do this to your own account' }];
  const [rows] = await db.query(
    `SELECT id, name, email, role FROM users WHERE id = ? AND deleted_at IS NULL${lock ? ' FOR UPDATE' : ''}`,
    [id],
  );
  if (!rows.length) return [404, { error: 'User not found' }];
  if (rows[0].role === 'platform_admin') {
    return [409, { error: 'Remove the platform administrator role first' }];
  }
  return [200, rows[0]];
}

// PATCH /users/:id/suspension  { suspended }
router.patch('/users/:id/suspension', handle(async (req, res) => {
  const suspended = req.body?.suspended;
  if (typeof suspended !== 'boolean') return res.status(400).json({ error: 'suspended must be true or false' });
  const [status, user] = await target(req);
  if (status !== 200) return res.status(status).json(user);
  await pool.query(`UPDATE users SET suspended_at = ${suspended ? 'NOW()' : 'NULL'} WHERE id = ?`, [user.id]);
  await record(req, {
    category: 'accounts',
    action: suspended ? 'user_suspended' : 'user_restored',
    target: user.email,
  });
  res.json({ id: user.id, suspended });
}));

// POST /users/:id/reset-password  -> a one-time password for the administrator to hand over
router.post('/users/:id/reset-password', handle(async (req, res) => {
  const [status, user] = await target(req);
  if (status !== 200) return res.status(status).json(user);
  const temporaryPassword = crypto.randomBytes(9).toString('base64url');
  const hash = await bcrypt.hash(temporaryPassword, 10);
  await pool.query('UPDATE users SET password_hash = ? WHERE id = ?', [hash, user.id]);
  await record(req, { category: 'accounts', action: 'password_reset', target: user.email });
  res.json({ temporaryPassword });
}));

// DELETE /users/:id
// Personal details are erased and the account can no longer sign in. Orders stay,
// because the pharmacy's records need them.
router.delete('/users/:id', handle(async (req, res) => {
  await transaction(pool, res, async (conn) => {
    const [status, user] = await target(req, conn, { lock: true });
    if (status !== 200) return [status, user];
    const [[open]] = await conn.query(
      `SELECT COUNT(*) AS count FROM orders
        WHERE user_id = ? AND status NOT IN ('completed', 'rejected', 'cancelled')`,
      [user.id],
    );
    if (open.count) return [409, { error: 'This account has orders in progress; finish or cancel them first' }];

    await conn.query('UPDATE pharmacies SET admin_user_id = NULL WHERE admin_user_id = ?', [user.id]);
    for (const table of ['user_addresses', 'user_identities', 'user_notification_preferences', 'medication_schedules']) {
      await conn.query(`DELETE FROM ${table} WHERE user_id = ?`, [user.id]);
    }
    const unusable = await bcrypt.hash(crypto.randomBytes(32).toString('hex'), 10);
    await conn.query(
      `UPDATE users SET name = 'حساب محذوف', email = ?, password_hash = ?, role = 'patient',
              phone = NULL, date_of_birth = NULL, avatar_url = NULL, deleted_at = NOW()
        WHERE id = ?`,
      [`deleted-${user.id}@deleted.invalid`, unusable, user.id],
    );
    await record(req, { category: 'accounts', action: 'user_deleted', target: user.email, deletion: true }, conn);
    return [204];
  });
}));

module.exports = router;
