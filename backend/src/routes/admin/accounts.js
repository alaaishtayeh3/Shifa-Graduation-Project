// Platform administrator: creating, suspending, resetting and deleting accounts.
const crypto = require('crypto');
const { Router } = require('express');
const bcrypt = require('bcryptjs');

const pool = require('../../config/db');
const { record } = require('../../services/audit');
const { handle, text, positiveId, transaction } = require('../../services/http');
const { openOrders, eraseAccount } = require('../../services/accountDeletion');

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
  // A new password also ends every session the account had open.
  await pool.query('UPDATE users SET password_hash = ?, token_version = token_version + 1 WHERE id = ?', [
    hash,
    user.id,
  ]);
  // A new password answers any "I forgot my password" request from this account.
  await pool.query(
    'UPDATE password_reset_requests SET handled_at = NOW(), handled_by = ? WHERE user_id = ? AND handled_at IS NULL',
    [req.user.id, user.id],
  );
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
    if (await openOrders(conn, user.id)) {
      return [409, { error: 'This account has orders in progress; finish or cancel them first' }];
    }
    await eraseAccount(conn, user.id);
    await record(req, { category: 'accounts', action: 'user_deleted', target: user.email, deletion: true }, conn);
    return [204];
  });
}));

// GET /password-reset-requests -> open "I forgot my password" requests, oldest first
router.get('/password-reset-requests', handle(async (req, res) => {
  const [rows] = await pool.query(
    `SELECT r.id, r.user_id AS userId, u.name, u.email, u.phone, u.role, r.contact, r.created_at AS createdAt
       FROM password_reset_requests r JOIN users u ON u.id = r.user_id
      WHERE r.handled_at IS NULL AND u.deleted_at IS NULL
      ORDER BY r.created_at`,
  );
  res.json(rows);
}));

// POST /password-reset-requests/:id/dismiss -> closed without a new password
router.post('/password-reset-requests/:id/dismiss', handle(async (req, res) => {
  const id = positiveId(req.params.id);
  if (!id) return res.status(400).json({ error: 'Invalid request id' });
  const [r] = await pool.query(
    'UPDATE password_reset_requests SET handled_at = NOW(), handled_by = ? WHERE id = ? AND handled_at IS NULL',
    [req.user.id, id],
  );
  if (!r.affectedRows) return res.status(404).json({ error: 'Request not found' });
  res.status(204).end();
}));

module.exports = router;
