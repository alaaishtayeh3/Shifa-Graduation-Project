const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth, requireRole } = require('../middleware/auth');

const router = Router();

// GET /api/medicines?search=para
router.get('/', async (req, res, next) => {
  try {
    const search = (req.query.search || '').trim();
    const like = `%${search}%`;
    const [rows] = await pool.query(
      `SELECT id, name, generic_name AS genericName, strength, category,
              requires_prescription AS requiresPrescription,
              (SELECT COUNT(*) FROM pharmacy_medicines pm JOIN pharmacies p ON p.id = pm.pharmacy_id
                WHERE pm.medicine_id = medicines.id AND p.suspended_at IS NULL) AS offerCount
         FROM medicines
        WHERE ? = '' OR name LIKE ? OR generic_name LIKE ?
        ORDER BY name`,
      [search, like, like],
    );
    res.json(rows.map((r) => ({ ...r, requiresPrescription: !!r.requiresPrescription })));
  } catch (err) {
    next(err);
  }
});

// GET /api/medicines/:id/offers  -> price and availability per pharmacy
router.get('/:id/offers', async (req, res, next) => {
  try {
    const [rows] = await pool.query(
      `SELECT p.id AS pharmacyId, p.name AS pharmacyName, p.area, pm.price,
              (pm.available AND (pm.expiry_date IS NULL OR pm.expiry_date >= CURDATE())) AS available
         FROM pharmacy_medicines pm
         JOIN pharmacies p ON p.id = pm.pharmacy_id
        WHERE pm.medicine_id = ? AND p.suspended_at IS NULL
        ORDER BY pm.price`,
      [req.params.id],
    );
    res.json(
      rows.map((r) => ({ ...r, price: Number(r.price), available: !!r.available })),
    );
  } catch (err) {
    next(err);
  }
});

// POST /api/medicines  (pharmacy or platform admins add to the shared catalog)
router.post('/', requireAuth, requireRole('pharmacy_admin', 'platform_admin'), async (req, res, next) => {
  try {
    const { name, genericName, strength, category, requiresPrescription = false } = req.body || {};
    if (!name || !genericName || !strength || !category) {
      return res
        .status(400)
        .json({ error: 'name, genericName, strength and category are required' });
    }
    const [r] = await pool.query(
      `INSERT INTO medicines (name, generic_name, strength, category, requires_prescription)
       VALUES (?, ?, ?, ?, ?)`,
      [name, genericName, strength, category, !!requiresPrescription],
    );
    res.status(201).json({
      id: r.insertId,
      name,
      genericName,
      strength,
      category,
      requiresPrescription: !!requiresPrescription,
    });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
