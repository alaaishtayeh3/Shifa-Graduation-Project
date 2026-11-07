const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth, requireRole } = require('../middleware/auth');

const router = Router();

router.use(requireAuth, requireRole('platform_admin'));
router.use('/reports', require('./reports')('platform'));

const ROLES = ['patient', 'pharmacy_admin', 'platform_admin'];

// GET /api/platform-admin/stats
router.get('/stats', async (req, res, next) => {
  try {
    const [[stats]] = await pool.query(
      `SELECT (SELECT COUNT(*) FROM users) AS users,
              (SELECT COUNT(*) FROM pharmacies) AS pharmacies,
              (SELECT COUNT(*) FROM medicines) AS medicines,
              (SELECT COUNT(*) FROM pharmacy_medicines WHERE available) AS availableOffers,
              (SELECT COUNT(*) FROM orders) AS orders,
              (SELECT COUNT(*) FROM donations WHERE status = 'pending_review') AS donationsToReview,
              (SELECT COUNT(*) FROM ratings) AS ratings`,
    );
    res.json(stats);
  } catch (err) {
    next(err);
  }
});

// GET /api/platform-admin/users
router.get('/users', async (req, res, next) => {
  try {
    const [rows] = await pool.query(
      'SELECT id, name, email, role, created_at AS createdAt FROM users ORDER BY id',
    );
    res.json(rows);
  } catch (err) {
    next(err);
  }
});

// PATCH /api/platform-admin/users/:id/role  { role }
router.patch('/users/:id/role', async (req, res, next) => {
  const { role } = req.body || {};
  if (!ROLES.includes(role)) {
    return res.status(400).json({ error: `role must be one of: ${ROLES.join(', ')}` });
  }
  if (role === 'pharmacy_admin') {
    return res.status(400).json({ error: 'Assign a patient to a pharmacy to grant the pharmacy_admin role' });
  }
  const userId = Number(req.params.id);
  if (!Number.isInteger(userId) || userId < 1) return res.status(400).json({ error: 'Invalid user id' });
  if (userId === req.user.id && role !== 'platform_admin') {
    return res.status(400).json({ error: 'You cannot remove your own admin role' });
  }

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const [users] = await conn.query('SELECT id FROM users WHERE id = ? FOR UPDATE', [userId]);
    if (!users.length) {
      await conn.rollback();
      return res.status(404).json({ error: 'User not found' });
    }
    // A manager changing to another role is unassigned in the same transaction.
    await conn.query('UPDATE pharmacies SET admin_user_id = NULL WHERE admin_user_id = ?', [userId]);
    await conn.query('UPDATE users SET role = ? WHERE id = ?', [role, userId]);
    await conn.commit();
    res.json({ id: userId, role });
  } catch (err) {
    await conn.rollback();
    next(err);
  } finally {
    conn.release();
  }
});

// DELETE /api/platform-admin/ratings/:id  -> remove an abusive or fake rating
router.delete('/ratings/:id', async (req, res, next) => {
  try {
    const [r] = await pool.query('DELETE FROM ratings WHERE id = ?', [req.params.id]);
    if (!r.affectedRows) return res.status(404).json({ error: 'Rating not found' });
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});

// GET /api/platform-admin/pharmacies  -> every pharmacy with its admin (if any)
router.get('/pharmacies', async (req, res, next) => {
  try {
    const [rows] = await pool.query(
      `SELECT p.id, p.name, p.area, p.admin_user_id AS adminUserId, u.name AS adminName,
              u.email AS adminEmail
         FROM pharmacies p LEFT JOIN users u ON u.id = p.admin_user_id
        ORDER BY p.name`,
    );
    res.json(rows);
  } catch (err) {
    next(err);
  }
});

// POST /api/platform-admin/pharmacies  { name, area, adminUserId }
router.post('/pharmacies', async (req, res, next) => {
  const { name, area, adminUserId } = req.body || {};
  if (typeof name !== 'string' || !name.trim() || typeof area !== 'string' || !area.trim()) {
    return res.status(400).json({ error: 'name and area are required' });
  }
  if (!Number.isInteger(adminUserId) || adminUserId < 1) {
    return res.status(400).json({ error: 'An eligible patient adminUserId is required' });
  }

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const [users] = await conn.query('SELECT id, role FROM users WHERE id = ? FOR UPDATE', [adminUserId]);
    if (!users.length) {
      await conn.rollback();
      return res.status(404).json({ error: 'Manager account not found' });
    }
    if (users[0].role !== 'patient') {
      await conn.rollback();
      return res.status(409).json({ error: 'Only an unassigned patient account can be a pharmacy manager' });
    }
    const [assignments] = await conn.query('SELECT id FROM pharmacies WHERE admin_user_id = ? FOR UPDATE', [adminUserId]);
    if (assignments.length) {
      await conn.rollback();
      return res.status(409).json({ error: 'This account already manages a pharmacy' });
    }

    const [created] = await conn.query(
      'INSERT INTO pharmacies (name, area, admin_user_id) VALUES (?, ?, ?)',
      [name.trim().slice(0, 160), area.trim().slice(0, 120), adminUserId],
    );
    await conn.query("UPDATE users SET role = 'pharmacy_admin' WHERE id = ? AND role = 'patient'", [adminUserId]);
    await conn.commit();
    res.status(201).json({ id: created.insertId, name: name.trim(), area: area.trim(), adminUserId });
  } catch (err) {
    await conn.rollback();
    if (err.code === 'ER_DUP_ENTRY') return res.status(409).json({ error: 'This account already manages a pharmacy' });
    next(err);
  } finally {
    conn.release();
  }
});

// PUT /api/platform-admin/pharmacies/:id/admin  { userId }
router.put('/pharmacies/:id/admin', async (req, res, next) => {
  const pharmacyId = Number(req.params.id);
  const { userId } = req.body || {};
  if (!Number.isInteger(pharmacyId) || pharmacyId < 1) return res.status(400).json({ error: 'Invalid pharmacy id' });
  if (!Number.isInteger(userId) || userId < 1) return res.status(400).json({ error: 'userId must be an eligible patient account' });

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const [initialPharmacy] = await conn.query('SELECT admin_user_id AS adminUserId FROM pharmacies WHERE id = ?', [pharmacyId]);
    if (!initialPharmacy.length) {
      await conn.rollback();
      return res.status(404).json({ error: 'Pharmacy not found' });
    }
    const managerIds = [...new Set([userId, initialPharmacy[0].adminUserId].filter((id) => id !== null))].sort((a, b) => a - b);
    const [lockedUsers] = await conn.query('SELECT id, role FROM users WHERE id IN (?) ORDER BY id FOR UPDATE', [managerIds]);
    const candidate = lockedUsers.find((user) => user.id === userId);
    if (!candidate) {
      await conn.rollback();
      return res.status(404).json({ error: 'User not found' });
    }
    const [pharmacies] = await conn.query('SELECT id, admin_user_id AS adminUserId FROM pharmacies WHERE id = ? FOR UPDATE', [pharmacyId]);
    if (!pharmacies.length) {
      await conn.rollback();
      return res.status(404).json({ error: 'Pharmacy not found' });
    }
    if (pharmacies[0].adminUserId !== initialPharmacy[0].adminUserId) {
      await conn.rollback();
      return res.status(409).json({ error: 'The pharmacy manager changed during this request; please retry' });
    }
    const existingManagerId = pharmacies[0].adminUserId;
    if (existingManagerId === userId && candidate.role === 'pharmacy_admin') {
      await conn.commit();
      return res.json({ pharmacyId, adminUserId: userId });
    }
    if (candidate.role !== 'patient') {
      await conn.rollback();
      return res.status(409).json({ error: 'Only an unassigned patient account can be assigned as manager' });
    }
    const [assignments] = await conn.query('SELECT id FROM pharmacies WHERE admin_user_id = ? FOR UPDATE', [userId]);
    if (assignments.length) {
      await conn.rollback();
      return res.status(409).json({ error: 'This account already manages a pharmacy' });
    }
    await conn.query('UPDATE pharmacies SET admin_user_id = ? WHERE id = ?', [userId, pharmacyId]);
    if (existingManagerId !== null) {
      await conn.query("UPDATE users SET role = 'patient' WHERE id = ? AND role = 'pharmacy_admin'", [existingManagerId]);
    }
    await conn.query("UPDATE users SET role = 'pharmacy_admin' WHERE id = ? AND role = 'patient'", [userId]);
    await conn.commit();
    res.json({ pharmacyId, adminUserId: userId });
  } catch (err) {
    await conn.rollback();
    if (err.code === 'ER_DUP_ENTRY') return res.status(409).json({ error: 'This account already manages a pharmacy' });
    next(err);
  } finally {
    conn.release();
  }
});

// DELETE /api/platform-admin/pharmacies/:id/admin
// Removes the manager assignment and demotes the account in the same transaction.
router.delete('/pharmacies/:id/admin', async (req, res, next) => {
  const pharmacyId = Number(req.params.id);
  if (!Number.isInteger(pharmacyId) || pharmacyId < 1) return res.status(400).json({ error: 'Invalid pharmacy id' });
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const [initialRows] = await conn.query('SELECT admin_user_id AS adminUserId FROM pharmacies WHERE id = ?', [pharmacyId]);
    if (!initialRows.length) {
      await conn.rollback();
      return res.status(404).json({ error: 'Pharmacy not found' });
    }
    const initialManagerId = initialRows[0].adminUserId;
    if (initialManagerId !== null) {
      await conn.query('SELECT id FROM users WHERE id = ? FOR UPDATE', [initialManagerId]);
    }
    const [rows] = await conn.query('SELECT admin_user_id AS adminUserId FROM pharmacies WHERE id = ? FOR UPDATE', [pharmacyId]);
    if (!rows.length) {
      await conn.rollback();
      return res.status(404).json({ error: 'Pharmacy not found' });
    }
    const managerId = rows[0].adminUserId;
    if (managerId !== initialManagerId) {
      await conn.rollback();
      return res.status(409).json({ error: 'The pharmacy manager changed during this request; please retry' });
    }
    await conn.query('UPDATE pharmacies SET admin_user_id = NULL WHERE id = ?', [pharmacyId]);
    if (managerId !== null) {
      await conn.query("UPDATE users SET role = 'patient' WHERE id = ? AND role = 'pharmacy_admin'", [managerId]);
    }
    await conn.commit();
    res.status(204).end();
  } catch (err) {
    await conn.rollback();
    next(err);
  } finally {
    conn.release();
  }
});

module.exports = router;
