// What the platform publishes to everyone: its rules, videos, announcements and the
// pharmacies' health and beauty products.
const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const { PRODUCT_CATEGORIES } = require('../services/catalog');
const { handle, positiveId } = require('../services/http');
const { loadSettings } = require('../services/settings');

const router = Router();

// GET /api/platform  -> the rules the app needs to know about
router.get('/platform', handle(async (req, res) => {
  res.json(await loadSettings());
}));

// GET /api/videos
router.get('/videos', handle(async (req, res) => {
  const [rows] = await pool.query(
    'SELECT id, title_ar AS titleArabic, title_en AS titleEnglish, url FROM videos ORDER BY id DESC',
  );
  res.json(rows);
}));

// GET /api/announcements  -> the ones meant for the signed-in account
router.get('/announcements', requireAuth, handle(async (req, res) => {
  const audiences = {
    patient: ['all', 'patients'],
    pharmacy_admin: ['all', 'pharmacies'],
    platform_admin: ['all', 'patients', 'pharmacies'],
  }[req.user.role];
  const [rows] = await pool.query(
    `SELECT id, title, body, created_at AS createdAt
       FROM announcements WHERE audience IN (?) ORDER BY id DESC LIMIT 20`,
    [audiences],
  );
  res.json(rows);
}));

// GET /api/products?search=&category=&pharmacyId=
router.get('/products', handle(async (req, res) => {
  const search = String(req.query.search || '').trim();
  const category = String(req.query.category || '');
  if (category && !PRODUCT_CATEGORIES.includes(category)) {
    return res.status(400).json({ error: `category must be one of: ${PRODUCT_CATEGORIES.join(', ')}` });
  }
  const pharmacyId = positiveId(req.query.pharmacyId) || 0;
  const [rows] = await pool.query(
    `SELECT pr.id, pr.name, pr.category, pr.price,
            p.id AS pharmacyId, p.name AS pharmacyName, p.area, p.phone
       FROM pharmacy_products pr JOIN pharmacies p ON p.id = pr.pharmacy_id
      WHERE pr.available AND p.suspended_at IS NULL
        AND (? = '' OR pr.name LIKE ?) AND (? = '' OR pr.category = ?) AND (? = 0 OR p.id = ?)
      ORDER BY pr.name, pr.price LIMIT 300`,
    [search, `%${search}%`, category, category, pharmacyId, pharmacyId],
  );
  res.json(rows.map((r) => ({ ...r, price: Number(r.price) })));
}));

module.exports = router;
