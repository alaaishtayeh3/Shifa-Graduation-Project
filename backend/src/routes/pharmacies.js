const { Router } = require('express');

const pool = require('../config/db');
const { loadPharmacy, loadHours, shape, isOpenNow, COLUMNS } = require('../services/pharmacies');

const router = Router();

// GET /api/pharmacies?area=رام الله&delivery=true
router.get('/', async (req, res, next) => {
  try {
    const area = (req.query.area || '').trim();
    const deliveryOnly = req.query.delivery === 'true';
    const [rows] = await pool.query(
      `SELECT ${COLUMNS} FROM pharmacies
        WHERE (? = '' OR area = ?) AND (? = 0 OR delivery_available)
        ORDER BY name`,
      [area, area, deliveryOnly ? 1 : 0],
    );
    const result = await Promise.all(
      rows.map(async (row) => ({
        ...shape(row),
        openNow: isOpenNow(await loadHours(row.id)),
      })),
    );
    res.json(result);
  } catch (err) {
    next(err);
  }
});

// GET /api/pharmacies/:id/ratings?limit=20&offset=0
// Average, how many ratings of each star, and the newest reviews (first name only).
router.get('/:id/ratings', async (req, res, next) => {
  try {
    const limit = req.query.limit === undefined ? 20 : Number(req.query.limit);
    const offset = req.query.offset === undefined ? 0 : Number(req.query.offset);
    if (!Number.isInteger(limit) || limit < 1 || limit > 100 || !Number.isInteger(offset) || offset < 0) {
      return res.status(400).json({ error: 'limit must be 1-100 and offset 0 or more' });
    }
    const [pharmacy] = await pool.query('SELECT id FROM pharmacies WHERE id = ?', [req.params.id]);
    if (!pharmacy.length) return res.status(404).json({ error: 'Pharmacy not found' });

    const [breakdown] = await pool.query(
      'SELECT stars, COUNT(*) AS count FROM ratings WHERE pharmacy_id = ? GROUP BY stars',
      [req.params.id],
    );
    const counts = { 1: 0, 2: 0, 3: 0, 4: 0, 5: 0 };
    let total = 0;
    let sum = 0;
    for (const { stars, count } of breakdown) {
      counts[stars] = Number(count);
      total += Number(count);
      sum += stars * Number(count);
    }
    const [ratings] = await pool.query(
      `SELECT r.id, r.stars, r.comment, r.created_at AS createdAt,
              SUBSTRING_INDEX(u.name, ' ', 1) AS reviewer
         FROM ratings r JOIN users u ON u.id = r.user_id
        WHERE r.pharmacy_id = ? ORDER BY r.id DESC LIMIT ? OFFSET ?`,
      [req.params.id, limit, offset],
    );
    res.json({
      average: total ? Math.round((sum / total) * 10) / 10 : null,
      count: total,
      breakdown: counts,
      ratings,
    });
  } catch (err) {
    next(err);
  }
});

// GET /api/pharmacies/:id  -> details, weekly hours and delivery zones
router.get('/:id', async (req, res, next) => {
  try {
    const pharmacy = await loadPharmacy(req.params.id);
    if (!pharmacy) return res.status(404).json({ error: 'Pharmacy not found' });
    res.json(pharmacy);
  } catch (err) {
    next(err);
  }
});

module.exports = router;
