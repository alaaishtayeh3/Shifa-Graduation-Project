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

// What a customer can use in place of a medicine, found from the catalog and real stock.
//   sameIngredient  other products with the same active ingredient (strength may differ)
//   sameCategory    other active ingredients sold under the same category: similar purpose,
//                   but never a like-for-like swap, so the app asks for a pharmacist's advice
// Products somebody has in stock come first, cheapest first.
const ALTERNATIVE_COLUMNS = `m.id, m.name, m.generic_name AS genericName, m.strength, m.category,
  m.requires_prescription AS requiresPrescription,
  COUNT(pm.medicine_id) AS availableOffers, MIN(pm.price) AS lowestPrice`;

const ALTERNATIVE_JOIN = `FROM medicines m
  LEFT JOIN (
    SELECT pm.medicine_id, pm.price
      FROM pharmacy_medicines pm
      JOIN pharmacies p ON p.id = pm.pharmacy_id
     WHERE p.suspended_at IS NULL AND pm.available
       AND (pm.expiry_date IS NULL OR pm.expiry_date >= CURDATE())
       AND (pm.quantity IS NULL OR pm.quantity > 0)
  ) pm ON pm.medicine_id = m.id`;

const alternativeRow = (r) => ({
  id: r.id,
  name: r.name,
  genericName: r.genericName,
  strength: r.strength,
  category: r.category,
  requiresPrescription: !!r.requiresPrescription,
  availableOffers: Number(r.availableOffers),
  lowestPrice: r.lowestPrice === null ? null : Number(r.lowestPrice),
});

// GET /api/medicines/:id/alternatives
router.get('/:id/alternatives', async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    const [found] = await pool.query(
      `SELECT id, name, generic_name AS genericName, category,
              requires_prescription AS requiresPrescription
         FROM medicines WHERE id = ?`,
      [Number.isInteger(id) ? id : 0],
    );
    if (!found.length) return res.status(404).json({ error: 'Medicine not found' });
    const medicine = found[0];

    const [sameIngredient] = await pool.query(
      `SELECT ${ALTERNATIVE_COLUMNS} ${ALTERNATIVE_JOIN}
        WHERE m.id <> ? AND LOWER(TRIM(m.generic_name)) = LOWER(TRIM(?))
        GROUP BY m.id
        ORDER BY (COUNT(pm.medicine_id) > 0) DESC, MIN(pm.price), m.name
        LIMIT 12`,
      [medicine.id, medicine.genericName],
    );
    const [sameCategory] = await pool.query(
      `SELECT ${ALTERNATIVE_COLUMNS} ${ALTERNATIVE_JOIN}
        WHERE m.id <> ? AND m.category = ?
          AND LOWER(TRIM(m.generic_name)) <> LOWER(TRIM(?))
        GROUP BY m.id
        ORDER BY (COUNT(pm.medicine_id) > 0) DESC, MIN(pm.price), m.name
        LIMIT 6`,
      [medicine.id, medicine.category, medicine.genericName],
    );
    res.json({
      medicine: {
        id: medicine.id,
        name: medicine.name,
        genericName: medicine.genericName,
        category: medicine.category,
        requiresPrescription: !!medicine.requiresPrescription,
      },
      sameIngredient: sameIngredient.map(alternativeRow),
      sameCategory: sameCategory.map(alternativeRow),
    });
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
