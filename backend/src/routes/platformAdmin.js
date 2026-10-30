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
  try {
    const { role } = req.body || {};
    if (!ROLES.includes(role)) {
      return res.status(400).json({ error: `role must be one of: ${ROLES.join(', ')}` });
    }
    if (Number(req.params.id) === req.user.id && role !== 'platform_admin') {
      return res.status(400).json({ error: 'You cannot remove your own admin role' });
    }
    const [r] = await pool.query('UPDATE users SET role = ? WHERE id = ?', [role, req.params.id]);
    if (!r.affectedRows) return res.status(404).json({ error: 'User not found' });
    res.json({ id: Number(req.params.id), role });
  } catch (err) {
    next(err);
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

// POST /api/platform-admin/pharmacies  { name, area, adminUserId? }
router.post('/pharmacies', async (req, res, next) => {
  try {
    const { name, area, adminUserId } = req.body || {};
    if (!name || !area) return res.status(400).json({ error: 'name and area are required' });

    const [r] = await pool.query('INSERT INTO pharmacies (name, area) VALUES (?, ?)', [name, area]);
    if (adminUserId) {
      const assigned = await assignAdmin(r.insertId, adminUserId);
      if (!assigned) {
        return res
          .status(201)
          .json({ id: r.insertId, name, area, warning: 'adminUserId not found, no admin assigned' });
      }
    }
    res.status(201).json({ id: r.insertId, name, area, adminUserId: adminUserId || null });
  } catch (err) {
    next(err);
  }
});

// PUT /api/platform-admin/pharmacies/:id/admin  { userId }
router.put('/pharmacies/:id/admin', async (req, res, next) => {
  try {
    const { userId } = req.body || {};
    if (!userId) return res.status(400).json({ error: 'userId is required' });

    const [ph] = await pool.query('SELECT id FROM pharmacies WHERE id = ?', [req.params.id]);
    if (!ph.length) return res.status(404).json({ error: 'Pharmacy not found' });

    if (!(await assignAdmin(req.params.id, userId))) {
      return res.status(404).json({ error: 'User not found' });
    }
    res.json({ pharmacyId: Number(req.params.id), adminUserId: Number(userId) });
  } catch (err) {
    next(err);
  }
});

// Makes the user a pharmacy_admin and links them to the pharmacy.
async function assignAdmin(pharmacyId, userId) {
  const [u] = await pool.query('SELECT id, role FROM users WHERE id = ?', [userId]);
  if (!u.length) return false;
  if (u[0].role === 'patient') {
    await pool.query("UPDATE users SET role = 'pharmacy_admin' WHERE id = ?", [userId]);
  }
  await pool.query('UPDATE pharmacies SET admin_user_id = ? WHERE id = ?', [userId, pharmacyId]);
  return true;
}

module.exports = router;
