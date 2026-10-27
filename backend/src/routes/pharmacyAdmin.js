const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth, requireRole } = require('../middleware/auth');

const router = Router();

router.use(requireAuth, requireRole('pharmacy_admin'));

// Resolve the pharmacy managed by the logged-in admin.
router.use(async (req, res, next) => {
  try {
    const [rows] = await pool.query('SELECT id, name, area FROM pharmacies WHERE admin_user_id = ?', [
      req.user.id,
    ]);
    if (!rows.length) {
      return res.status(403).json({ error: 'No pharmacy is assigned to this account' });
    }
    req.pharmacy = rows[0];
    next();
  } catch (err) {
    next(err);
  }
});

// GET /api/pharmacy-admin/pharmacy
router.get('/pharmacy', (req, res) => {
  res.json(req.pharmacy);
});

// GET /api/pharmacy-admin/inventory
router.get('/inventory', async (req, res, next) => {
  try {
    const [rows] = await pool.query(
      `SELECT m.id AS medicineId, m.name, m.generic_name AS genericName, m.strength,
              pm.price, pm.available
         FROM pharmacy_medicines pm
         JOIN medicines m ON m.id = pm.medicine_id
        WHERE pm.pharmacy_id = ?
        ORDER BY m.name`,
      [req.pharmacy.id],
    );
    res.json(rows.map((r) => ({ ...r, price: Number(r.price), available: !!r.available })));
  } catch (err) {
    next(err);
  }
});

// PUT /api/pharmacy-admin/inventory/:medicineId  { price, available }
// Adds the medicine to this pharmacy's stock or updates its price/availability.
router.put('/inventory/:medicineId', async (req, res, next) => {
  try {
    const { price, available = true } = req.body || {};
    const numericPrice = Number(price);
    if (price === undefined || !Number.isFinite(numericPrice) || numericPrice < 0) {
      return res.status(400).json({ error: 'price must be a non-negative number' });
    }

    const [med] = await pool.query('SELECT id FROM medicines WHERE id = ?', [
      req.params.medicineId,
    ]);
    if (!med.length) return res.status(404).json({ error: 'Medicine not found' });

    await pool.query(
      `INSERT INTO pharmacy_medicines (pharmacy_id, medicine_id, price, available)
       VALUES (?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE price = VALUES(price), available = VALUES(available)`,
      [req.pharmacy.id, req.params.medicineId, numericPrice, !!available],
    );
    res.json({
      medicineId: Number(req.params.medicineId),
      price: numericPrice,
      available: !!available,
    });
  } catch (err) {
    next(err);
  }
});

// DELETE /api/pharmacy-admin/inventory/:medicineId
router.delete('/inventory/:medicineId', async (req, res, next) => {
  try {
    const [r] = await pool.query(
      'DELETE FROM pharmacy_medicines WHERE pharmacy_id = ? AND medicine_id = ?',
      [req.pharmacy.id, req.params.medicineId],
    );
    if (!r.affectedRows) return res.status(404).json({ error: 'Not in this pharmacy\'s stock' });
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});

module.exports = router;
