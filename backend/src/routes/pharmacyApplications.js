// A patient applying to register a pharmacy on the platform.
const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth, requireRole } = require('../middleware/auth');
const { handle, text, transaction } = require('../services/http');
const { loadSettings } = require('../services/settings');

const router = Router();

router.use(requireAuth, requireRole('patient'));

const MINE = `
  SELECT id, pharmacy_name AS pharmacyName, area, address, phone,
         license_number AS licenseNumber, status, review_note AS reviewNote,
         created_at AS createdAt
    FROM pharmacy_applications`;

router.get('/', handle(async (req, res) => {
  const [rows] = await pool.query(`${MINE} WHERE user_id = ? ORDER BY id DESC`, [req.user.id]);
  res.json(rows);
}));

// POST /api/pharmacy-applications  { pharmacyName, area, address, phone, licenseNumber }
router.post('/', handle(async (req, res) => {
  const fields = {
    pharmacyName: text(req.body?.pharmacyName, 160),
    area: text(req.body?.area, 120),
    address: text(req.body?.address, 255),
    phone: text(req.body?.phone, 30),
    licenseNumber: text(req.body?.licenseNumber, 60),
  };
  if (Object.values(fields).some((value) => !value)) {
    return res.status(400).json({ error: `${Object.keys(fields).join(', ')} are required` });
  }
  if (!(await loadSettings()).acceptApplications) {
    return res.status(409).json({ error: 'The platform is not taking new pharmacy applications now' });
  }
  await transaction(pool, res, async (conn) => {
    // Locking the account stops two applications being sent at the same moment.
    await conn.query('SELECT id FROM users WHERE id = ? FOR UPDATE', [req.user.id]);
    const [pending] = await conn.query(
      "SELECT id FROM pharmacy_applications WHERE user_id = ? AND status = 'pending'",
      [req.user.id],
    );
    if (pending.length) return [409, { error: 'You already have an application under review' }];
    const [r] = await conn.query(
      `INSERT INTO pharmacy_applications (user_id, pharmacy_name, area, address, phone, license_number)
       VALUES (?, ?, ?, ?, ?, ?)`,
      [req.user.id, ...Object.values(fields)],
    );
    const [rows] = await conn.query(`${MINE} WHERE id = ?`, [r.insertId]);
    return [201, rows[0]];
  });
}));

module.exports = router;
