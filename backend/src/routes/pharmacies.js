const { Router } = require('express');

const pool = require('../config/db');

const router = Router();

// GET /api/pharmacies?area=رام الله
router.get('/', async (req, res, next) => {
  try {
    const area = (req.query.area || '').trim();
    const [rows] = await pool.query(
      `SELECT id, name, area FROM pharmacies WHERE ? = '' OR area = ? ORDER BY name`,
      [area, area],
    );
    res.json(rows);
  } catch (err) {
    next(err);
  }
});

module.exports = router;
