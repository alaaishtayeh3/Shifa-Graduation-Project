const { Router } = require('express');
const stock = require('../services/stockForecast');

const pool = require('../config/db');
const { requireAuth, requireRole } = require('../middleware/auth');
const { loadPharmacy } = require('../services/pharmacies');
const { isValidDate, palestineNow, addDays } = require('../services/time');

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
    if (rows.length > 1) {
      return res.status(409).json({ error: 'This account has multiple pharmacy assignments; contact a platform administrator' });
    }
    req.pharmacy = rows[0];
    next();
  } catch (err) {
    next(err);
  }
});

router.use('/orders', require('./pharmacyOrders'));
router.use('/alerts', require('./pharmacyAlerts'));
router.use('/reports', require('./reports')('pharmacy'));
router.use('/', require('./pharmacyCatalog'));

// GET /api/pharmacy-admin/pharmacy
router.get('/pharmacy', async (req, res, next) => {
  try {
    res.json(await loadPharmacy(req.pharmacy.id, { includeSuspended: true }));
  } catch (err) {
    next(err);
  }
});

const TIME = /^([01]\d|2[0-3]):[0-5]\d$/;

// PUT /api/pharmacy-admin/pharmacy
// { name?, area?, address?, phone?, latitude?, longitude?, deliveryAvailable? }
// Only the fields that are sent are changed; send null to clear address, phone or coordinates.
router.put('/pharmacy', async (req, res, next) => {
  try {
    const body = req.body || {};
    const updates = {};

    for (const field of ['name', 'area']) {
      if (field in body) {
        if (typeof body[field] !== 'string' || !body[field].trim()) {
          return res.status(400).json({ error: `${field} cannot be empty` });
        }
        updates[field] = body[field].trim().slice(0, field === 'name' ? 160 : 120);
      }
    }
    if ('address' in body) {
      updates.address = body.address === null ? null : String(body.address).trim().slice(0, 255);
    }
    if ('phone' in body) {
      if (body.phone !== null && !/^\+?[0-9 \-]{6,20}$/.test(body.phone)) {
        return res.status(400).json({ error: 'phone must be 6-20 digits (spaces, - and a leading + allowed)' });
      }
      updates.phone = body.phone;
    }
    if ('latitude' in body || 'longitude' in body) {
      const { latitude, longitude } = body;
      const bothNull = latitude === null && longitude === null;
      const valid =
        Number.isFinite(latitude) && Math.abs(latitude) <= 90 &&
        Number.isFinite(longitude) && Math.abs(longitude) <= 180;
      if (!bothNull && !valid) {
        return res
          .status(400)
          .json({ error: 'latitude (-90..90) and longitude (-180..180) must be sent together' });
      }
      updates.latitude = latitude;
      updates.longitude = longitude;
    }
    if ('deliveryAvailable' in body) {
      if (typeof body.deliveryAvailable !== 'boolean') {
        return res.status(400).json({ error: 'deliveryAvailable must be true or false' });
      }
      updates.delivery_available = body.deliveryAvailable;
    }

    const columns = Object.keys(updates);
    if (!columns.length) return res.status(400).json({ error: 'Nothing to update' });
    await pool.query(
      `UPDATE pharmacies SET ${columns.map((c) => `\`${c}\` = ?`).join(', ')} WHERE id = ?`,
      [...columns.map((c) => updates[c]), req.pharmacy.id],
    );
    res.json(await loadPharmacy(req.pharmacy.id, { includeSuspended: true }));
  } catch (err) {
    next(err);
  }
});

// PUT /api/pharmacy-admin/hours
// [{ day: 0-6 (0 = Sunday), closed: true } | { day, opens: "08:30", closes: "21:00" }, ...]
// Replaces the whole weekly schedule; days left out count as not published.
router.put('/hours', async (req, res, next) => {
  try {
    const days = req.body;
    if (!Array.isArray(days) || days.length > 7) {
      return res.status(400).json({ error: 'Send a list of up to 7 days' });
    }
    const seen = new Set();
    for (const d of days) {
      if (!d || !Number.isInteger(d.day) || d.day < 0 || d.day > 6 || seen.has(d.day)) {
        return res.status(400).json({ error: 'each entry needs a unique day from 0 to 6' });
      }
      seen.add(d.day);
      if (d.closed === true) continue;
      if (!TIME.test(d.opens || '') || !TIME.test(d.closes || '') || d.opens >= d.closes) {
        return res.status(400).json({
          error: `day ${d.day}: opens and closes must be HH:MM with opens before closes (or send closed: true)`,
        });
      }
    }

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();
      await conn.query('DELETE FROM pharmacy_hours WHERE pharmacy_id = ?', [req.pharmacy.id]);
      for (const d of days) {
        await conn.query(
          'INSERT INTO pharmacy_hours (pharmacy_id, day_of_week, opens, closes, is_closed) VALUES (?, ?, ?, ?, ?)',
          [req.pharmacy.id, d.day, d.closed ? null : d.opens, d.closed ? null : d.closes, !!d.closed],
        );
      }
      await conn.commit();
    } catch (err) {
      await conn.rollback();
      throw err;
    } finally {
      conn.release();
    }
    res.json(await loadPharmacy(req.pharmacy.id, { includeSuspended: true }));
  } catch (err) {
    next(err);
  }
});

// PUT /api/pharmacy-admin/delivery-zones   [{ area, fee }, ...]
// Replaces the list of areas this pharmacy delivers to.
router.put('/delivery-zones', async (req, res, next) => {
  try {
    const zones = req.body;
    if (!Array.isArray(zones) || zones.length > 100) {
      return res.status(400).json({ error: 'Send a list of zones' });
    }
    const areas = new Set();
    for (const z of zones) {
      const area = z && typeof z.area === 'string' ? z.area.trim() : '';
      if (!area || area.length > 120 || !Number.isFinite(z.fee) || z.fee < 0 || areas.has(area)) {
        return res
          .status(400)
          .json({ error: 'each zone needs a unique area name and a fee of 0 or more' });
      }
      areas.add(area);
    }

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();
      await conn.query('DELETE FROM delivery_zones WHERE pharmacy_id = ?', [req.pharmacy.id]);
      for (const z of zones) {
        await conn.query('INSERT INTO delivery_zones (pharmacy_id, area, fee) VALUES (?, ?, ?)', [
          req.pharmacy.id,
          z.area.trim(),
          z.fee,
        ]);
      }
      await conn.commit();
    } catch (err) {
      await conn.rollback();
      throw err;
    } finally {
      conn.release();
    }
    res.json(await loadPharmacy(req.pharmacy.id, { includeSuspended: true }));
  } catch (err) {
    next(err);
  }
});

// GET /api/pharmacy-admin/inventory
router.get('/inventory', async (req, res, next) => {
  try {
    const [rows] = await pool.query(
      `SELECT m.id AS medicineId, m.name, m.generic_name AS genericName, m.strength,
              pm.price, pm.available, pm.quantity, pm.low_stock_threshold AS lowStockThreshold,
              DATE_FORMAT(pm.expiry_date, '%Y-%m-%d') AS expiryDate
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

// GET /api/pharmacy-admin/inventory/forecast
// For each medicine in stock: what patients ordered in the last 7 and 30 days (orders not
// rejected or cancelled), the daily rate, and when the recorded quantity would run out.
router.get('/inventory/forecast', async (req, res, next) => {
  try {
    const today = palestineNow().date;
    const from30 = addDays(today, -(stock.WINDOW_DAYS - 1));
    const from7 = addDays(today, -(stock.RECENT_DAYS - 1));
    const [rows] = await pool.query(
      `SELECT m.id AS medicineId, m.name, m.strength, pm.quantity, pm.available,
              pm.low_stock_threshold AS lowStockThreshold,
              COALESCE(SUM(CASE WHEN DATE(o.created_at) >= ? THEN oi.quantity END), 0) AS sold7,
              COALESCE(SUM(oi.quantity), 0) AS sold30
         FROM pharmacy_medicines pm
         JOIN medicines m ON m.id = pm.medicine_id
         LEFT JOIN order_items oi ON oi.medicine_id = pm.medicine_id
          AND oi.order_id IN (SELECT id FROM orders WHERE pharmacy_id = ? AND status NOT IN ('rejected', 'cancelled')
                                AND DATE(created_at) >= ?)
         LEFT JOIN orders o ON o.id = oi.order_id
        WHERE pm.pharmacy_id = ?
        GROUP BY m.id, m.name, m.strength, pm.quantity, pm.available, pm.low_stock_threshold`,
      [from7, req.pharmacy.id, from30, req.pharmacy.id],
    );
    const items = stock.forecast(rows, today, addDays);
    const count = (level) => items.filter((i) => i.level === level).length;
    res.json({
      today,
      windowDays: stock.WINDOW_DAYS,
      recentDays: stock.RECENT_DAYS,
      summary: { out: count('out'), critical: count('critical'), soon: count('soon'), unknown: count('unknown') },
      items,
    });
  } catch (err) {
    next(err);
  }
});

// PUT /api/pharmacy-admin/inventory/:medicineId
// { price, available?, quantity?, lowStockThreshold?, expiryDate? }
// Adds the medicine to this pharmacy's stock or updates it. quantity, lowStockThreshold and
// expiryDate keep their current value when left out; send null to clear quantity or expiryDate.
// A quantity of 0 always makes the medicine unavailable.
router.put('/inventory/:medicineId', async (req, res, next) => {
  try {
    const body = req.body || {};
    const numericPrice = Number(body.price);
    if (body.price === undefined || !Number.isFinite(numericPrice) || numericPrice < 0) {
      return res.status(400).json({ error: 'price must be a non-negative number' });
    }
    if ('quantity' in body && body.quantity !== null && !(Number.isInteger(body.quantity) && body.quantity >= 0)) {
      return res.status(400).json({ error: 'quantity must be a whole number from 0, or null' });
    }
    if ('lowStockThreshold' in body && !(Number.isInteger(body.lowStockThreshold) && body.lowStockThreshold >= 0)) {
      return res.status(400).json({ error: 'lowStockThreshold must be a whole number from 0' });
    }
    if ('expiryDate' in body && body.expiryDate !== null && !isValidDate(body.expiryDate)) {
      return res.status(400).json({ error: 'expiryDate must look like 2026-01-31, or null' });
    }

    const [med] = await pool.query('SELECT id FROM medicines WHERE id = ?', [
      req.params.medicineId,
    ]);
    if (!med.length) return res.status(404).json({ error: 'Medicine not found' });

    const [current] = await pool.query(
      `SELECT quantity, low_stock_threshold AS lowStockThreshold,
              DATE_FORMAT(expiry_date, '%Y-%m-%d') AS expiryDate
         FROM pharmacy_medicines WHERE pharmacy_id = ? AND medicine_id = ?`,
      [req.pharmacy.id, req.params.medicineId],
    );
    const old = current[0] || { quantity: null, lowStockThreshold: 5, expiryDate: null };
    const quantity = 'quantity' in body ? body.quantity : old.quantity;
    const lowStockThreshold = 'lowStockThreshold' in body ? body.lowStockThreshold : old.lowStockThreshold;
    const expiryDate = 'expiryDate' in body ? body.expiryDate : old.expiryDate;
    const available = quantity === 0 ? false : (body.available ?? true) === true;

    await pool.query(
      `INSERT INTO pharmacy_medicines
         (pharmacy_id, medicine_id, price, available, quantity, low_stock_threshold, expiry_date)
       VALUES (?, ?, ?, ?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE price = VALUES(price), available = VALUES(available),
         quantity = VALUES(quantity), low_stock_threshold = VALUES(low_stock_threshold),
         expiry_date = VALUES(expiry_date)`,
      [req.pharmacy.id, req.params.medicineId, numericPrice, available, quantity, lowStockThreshold, expiryDate],
    );
    res.json({
      medicineId: Number(req.params.medicineId),
      price: numericPrice,
      available,
      quantity,
      lowStockThreshold,
      expiryDate,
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
