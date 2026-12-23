const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const { stockFor } = require('../services/availability');

const router = Router();
router.use(requireAuth);

const MAX_WATCHES = 50;

// GET /api/watches - the medicines I am waiting for, with whether any pharmacy has them now.
router.get('/', async (req, res, next) => {
  try {
    const [rows] = await pool.query(
      `SELECT m.id AS medicineId, m.name, m.strength, w.created_at AS createdAt
         FROM medicine_watches w JOIN medicines m ON m.id = w.medicine_id
        WHERE w.user_id = ? ORDER BY w.created_at DESC, m.name`,
      [req.user.id],
    );
    const stock = await stockFor(rows.map((r) => r.medicineId));
    res.json(
      rows.map((r) => {
        const s = stock.get(r.medicineId);
        return {
          medicineId: r.medicineId,
          name: r.name,
          strength: r.strength,
          createdAt: r.createdAt,
          available: !!s,
          availableOffers: s ? s.offers : 0,
          lowestPrice: s ? s.lowestPrice : null,
        };
      }),
    );
  } catch (err) {
    next(err);
  }
});

// GET /api/watches/:medicineId - am I waiting for this one?
router.get('/:medicineId', async (req, res, next) => {
  try {
    const [rows] = await pool.query('SELECT 1 FROM medicine_watches WHERE user_id = ? AND medicine_id = ?', [
      req.user.id,
      Number(req.params.medicineId) || 0,
    ]);
    res.json({ watching: rows.length > 0 });
  } catch (err) {
    next(err);
  }
});

// PUT /api/watches/:medicineId - start waiting. Safe to repeat.
router.put('/:medicineId', async (req, res, next) => {
  try {
    const medicineId = Number(req.params.medicineId) || 0;
    const [found] = await pool.query('SELECT id FROM medicines WHERE id = ?', [medicineId]);
    if (!found.length) return res.status(404).json({ error: 'Medicine not found' });
    const [existing] = await pool.query('SELECT 1 FROM medicine_watches WHERE user_id = ? AND medicine_id = ?', [req.user.id, medicineId]);
    if (!existing.length) {
      const [[{ n }]] = await pool.query('SELECT COUNT(*) AS n FROM medicine_watches WHERE user_id = ?', [req.user.id]);
      if (n >= MAX_WATCHES) return res.status(409).json({ error: `You can wait for up to ${MAX_WATCHES} medicines` });
      await pool.query('INSERT INTO medicine_watches (user_id, medicine_id) VALUES (?, ?)', [req.user.id, medicineId]);
    }
    res.json({ watching: true });
  } catch (err) {
    next(err);
  }
});

// DELETE /api/watches/:medicineId - stop waiting. Safe to repeat.
router.delete('/:medicineId', async (req, res, next) => {
  try {
    await pool.query('DELETE FROM medicine_watches WHERE user_id = ? AND medicine_id = ?', [
      req.user.id,
      Number(req.params.medicineId) || 0,
    ]);
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});

module.exports = router;
