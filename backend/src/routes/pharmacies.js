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
