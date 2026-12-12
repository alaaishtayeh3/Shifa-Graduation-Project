const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth, requireRole } = require('../middleware/auth');
const { record } = require('../services/audit');

const router = Router();

router.use(requireAuth, requireRole('platform_admin'));
router.use('/reports', require('./reports')('platform'));
for (const section of ['accounts', 'catalog', 'orders', 'content', 'support', 'system']) {
  router.use('/', require(`./admin/${section}`));
}

const ROLES = ['patient', 'pharmacy_admin', 'platform_admin'];

// GET /api/platform-admin/stats
router.get('/stats', async (req, res, next) => {
  try {
    const [[stats]] = await pool.query(
      `SELECT (SELECT COUNT(*) FROM users WHERE deleted_at IS NULL) AS users,
              (SELECT COUNT(*) FROM pharmacies) AS pharmacies,
              (SELECT COUNT(*) FROM medicines) AS medicines,
              (SELECT COUNT(*) FROM pharmacy_medicines WHERE available) AS availableOffers,
              (SELECT COUNT(*) FROM orders) AS orders,
              (SELECT COUNT(*) FROM donations WHERE status = 'pending_review') AS donationsToReview,
              (SELECT COUNT(*) FROM ratings) AS ratings,
              (SELECT COUNT(*) FROM pharmacy_applications WHERE status = 'pending') AS pendingApplications,
              (SELECT COUNT(*) FROM complaints WHERE status <> 'closed') AS openComplaints`,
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
      `SELECT id, name, email, role, created_at AS createdAt, suspended_at IS NOT NULL AS suspended
         FROM users WHERE deleted_at IS NULL ORDER BY id`,
    );
    res.json(rows.map((r) => ({ ...r, suspended: !!r.suspended })));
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
    const [users] = await conn.query(
      'SELECT id, email FROM users WHERE id = ? AND deleted_at IS NULL FOR UPDATE',
      [userId],
    );
    if (!users.length) {
      await conn.rollback();
      return res.status(404).json({ error: 'User not found' });
    }
    // A manager changing to another role is unassigned in the same transaction.
    await conn.query('UPDATE pharmacies SET admin_user_id = NULL WHERE admin_user_id = ?', [userId]);
    await conn.query('UPDATE users SET role = ? WHERE id = ?', [role, userId]);
    await record(req, { category: 'accounts', action: `role_${role}`, target: users[0].email }, conn);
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
    const [found] = await pool.query(
      `SELECT p.name, r.stars FROM ratings r JOIN pharmacies p ON p.id = r.pharmacy_id WHERE r.id = ?`,
      [req.params.id],
    );
    const [r] = await pool.query('DELETE FROM ratings WHERE id = ?', [req.params.id]);
    if (!r.affectedRows) return res.status(404).json({ error: 'Rating not found' });
    await record(req, {
      category: 'content',
      action: 'rating_deleted',
      target: `${found[0].name} · ${found[0].stars}/5`,
      deletion: true,
    });
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});

// GET /api/platform-admin/pharmacies  -> every pharmacy with its admin (if any)
router.get('/pharmacies', async (req, res, next) => {
  try {
    const [rows] = await pool.query(
      `SELECT p.id, p.name, p.area, p.address, p.phone, p.license_number AS licenseNumber,
              p.suspended_at IS NOT NULL AS suspended, p.admin_user_id AS adminUserId,
              u.name AS adminName, u.email AS adminEmail
         FROM pharmacies p LEFT JOIN users u ON u.id = p.admin_user_id
        ORDER BY p.name`,
    );
    res.json(rows.map((r) => ({ ...r, suspended: !!r.suspended })));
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
    const [users] = await conn.query(
      'SELECT id, role, suspended_at AS suspendedAt FROM users WHERE id = ? AND deleted_at IS NULL FOR UPDATE',
      [adminUserId],
    );
    if (!users.length) {
      await conn.rollback();
      return res.status(404).json({ error: 'Manager account not found' });
    }
    if (users[0].role !== 'patient' || users[0].suspendedAt) {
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
    await record(req, { category: 'pharmacies', action: 'pharmacy_created', target: name.trim() }, conn);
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
    const [lockedUsers] = await conn.query(
      `SELECT id, role, email, suspended_at AS suspendedAt, deleted_at AS deletedAt
         FROM users WHERE id IN (?) ORDER BY id FOR UPDATE`,
      [managerIds],
    );
    const candidate = lockedUsers.find((user) => user.id === userId);
    if (!candidate || candidate.deletedAt) {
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
    if (candidate.role !== 'patient' || candidate.suspendedAt) {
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
    await record(req, { category: 'pharmacies', action: 'manager_assigned', target: candidate.email }, conn);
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
      const [[pharmacy]] = await conn.query('SELECT name FROM pharmacies WHERE id = ?', [pharmacyId]);
      await record(req, { category: 'pharmacies', action: 'manager_removed', target: pharmacy.name }, conn);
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
