const fs = require('fs');
const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth, requireRole } = require('../middleware/auth');
const { prescriptionUpload } = require('../middleware/upload');
const { loadOrder } = require('../services/orders');
const { loadSettings } = require('../services/settings');
const { palestineNow } = require('../services/time');

const router = Router();

router.use(requireAuth, requireRole('patient'));

const CANCELLABLE = ['awaiting_prescription', 'pending'];

function discard(file) {
  if (file) fs.unlink(file.path, () => {});
}

// POST /api/orders
// { pharmacyId, fulfillment: 'pickup'|'delivery', deliveryAddress?, deliveryArea?, notes?,
//   items: [{ medicineId, quantity }] }
// Delivery needs a deliveryArea that the pharmacy delivers to; its fee is added to the total.
router.post('/', async (req, res, next) => {
  const { pharmacyId, fulfillment, deliveryAddress, deliveryArea, notes, items } = req.body || {};

  if (!Number.isInteger(pharmacyId)) {
    return res.status(400).json({ error: 'pharmacyId is required' });
  }
  if (!['pickup', 'delivery'].includes(fulfillment)) {
    return res.status(400).json({ error: "fulfillment must be 'pickup' or 'delivery'" });
  }
  if (fulfillment === 'delivery' && !(deliveryAddress || '').trim()) {
    return res.status(400).json({ error: 'deliveryAddress is required for delivery' });
  }
  if (fulfillment === 'delivery' && !(deliveryArea || '').trim()) {
    return res.status(400).json({ error: 'deliveryArea is required for delivery' });
  }
  if (!Array.isArray(items) || !items.length || items.length > 50) {
    return res.status(400).json({ error: 'items must be a non-empty list' });
  }

  // Merge duplicate lines for the same medicine.
  const quantities = new Map();
  for (const item of items) {
    const { medicineId, quantity } = item || {};
    if (
      !Number.isInteger(medicineId) ||
      !Number.isInteger(quantity) ||
      quantity < 1 ||
      quantity > 50
    ) {
      return res
        .status(400)
        .json({ error: 'each item needs an integer medicineId and a quantity from 1 to 50' });
    }
    quantities.set(medicineId, (quantities.get(medicineId) || 0) + quantity);
  }

  try {
    const settings = await loadSettings();
    if (settings.maintenanceMode) {
      return res.status(409).json({ error: 'The platform is under maintenance and takes no new orders now' });
    }
    if (fulfillment === 'delivery' && !settings.deliveryEnabled) {
      return res.status(400).json({ error: 'Delivery is paused on the platform; choose pickup' });
    }
  } catch (err) {
    return next(err);
  }

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();

    const [pharmacy] = await conn.query(
      `SELECT id, delivery_available AS deliveryAvailable FROM pharmacies
        WHERE id = ? AND suspended_at IS NULL`,
      [pharmacyId],
    );
    if (!pharmacy.length) {
      await conn.rollback();
      return res.status(404).json({ error: 'Pharmacy not found' });
    }

    let deliveryFee = 0;
    if (fulfillment === 'delivery') {
      const [zone] = await conn.query(
        'SELECT fee FROM delivery_zones WHERE pharmacy_id = ? AND area = ?',
        [pharmacyId, deliveryArea.trim()],
      );
      if (!pharmacy[0].deliveryAvailable || !zone.length) {
        await conn.rollback();
        return res
          .status(400)
          .json({ error: `This pharmacy does not deliver to ${deliveryArea.trim()}` });
      }
      deliveryFee = Number(zone[0].fee);
    }

    const [stock] = await conn.query(
      `SELECT m.id, m.name, m.requires_prescription AS requiresPrescription,
              pm.price, pm.available, pm.quantity,
              DATE_FORMAT(pm.expiry_date, '%Y-%m-%d') AS expiryDate
         FROM pharmacy_medicines pm JOIN medicines m ON m.id = pm.medicine_id
        WHERE pm.pharmacy_id = ? AND pm.medicine_id IN (?)`,
      [pharmacyId, [...quantities.keys()]],
    );
    const byId = new Map(stock.map((s) => [s.id, s]));

    let total = 0;
    let needsPrescription = false;
    for (const [medicineId, quantity] of quantities) {
      const row = byId.get(medicineId);
      if (!row) {
        await conn.rollback();
        return res
          .status(400)
          .json({ error: `Medicine ${medicineId} is not sold by this pharmacy` });
      }
      if (!row.available || (row.expiryDate && row.expiryDate < palestineNow().date)) {
        await conn.rollback();
        return res.status(400).json({ error: `${row.name} is currently unavailable` });
      }
      if (row.quantity !== null && row.quantity < quantity) {
        await conn.rollback();
        return res
          .status(400)
          .json({ error: `Only ${row.quantity} of ${row.name} left in this pharmacy` });
      }
      total += Number(row.price) * quantity;
      if (row.requiresPrescription) needsPrescription = true;
    }

    const status = needsPrescription ? 'awaiting_prescription' : 'pending';
    const [order] = await conn.query(
      `INSERT INTO orders (user_id, pharmacy_id, fulfillment, delivery_address, delivery_area,
                           delivery_fee, status, total, notes)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        req.user.id,
        pharmacyId,
        fulfillment,
        fulfillment === 'delivery' ? deliveryAddress.trim() : null,
        fulfillment === 'delivery' ? deliveryArea.trim() : null,
        deliveryFee.toFixed(2),
        status,
        (total + deliveryFee).toFixed(2),
        notes ? String(notes).slice(0, 500) : null,
      ],
    );
    for (const [medicineId, quantity] of quantities) {
      await conn.query(
        'INSERT INTO order_items (order_id, medicine_id, quantity, unit_price) VALUES (?, ?, ?, ?)',
        [order.insertId, medicineId, quantity, byId.get(medicineId).price],
      );
    }

    await conn.commit();
    res.status(201).json(await loadOrder(order.insertId));
  } catch (err) {
    await conn.rollback();
    next(err);
  } finally {
    conn.release();
  }
});

// GET /api/orders  -> my orders, newest first
router.get('/', async (req, res, next) => {
  try {
    const [rows] = await pool.query(
      `SELECT o.id, o.status, o.fulfillment, o.total, o.created_at AS createdAt,
              p.name AS pharmacyName,
              (SELECT COUNT(*) FROM order_items oi WHERE oi.order_id = o.id) AS itemCount
         FROM orders o JOIN pharmacies p ON p.id = o.pharmacy_id
        WHERE o.user_id = ? ORDER BY o.id DESC`,
      [req.user.id],
    );
    res.json(rows.map((r) => ({ ...r, total: Number(r.total) })));
  } catch (err) {
    next(err);
  }
});

// Loads one of my orders or answers 404 (also for other people's orders).
async function myOrder(req, res) {
  const order = await loadOrder(req.params.id);
  if (!order || order.userId !== req.user.id) {
    res.status(404).json({ error: 'Order not found' });
    return null;
  }
  return order;
}

// GET /api/orders/:id
router.get('/:id', async (req, res, next) => {
  try {
    const order = await myOrder(req, res);
    if (order) res.json(order);
  } catch (err) {
    next(err);
  }
});

// POST /api/orders/:id/cancel
router.post('/:id/cancel', async (req, res, next) => {
  try {
    const order = await myOrder(req, res);
    if (!order) return;
    if (!CANCELLABLE.includes(order.status)) {
      return res
        .status(409)
        .json({ error: `An order that is ${order.status} cannot be cancelled` });
    }
    const [changed] = await pool.query(
      "UPDATE orders SET status = 'cancelled' WHERE id = ? AND status IN (?)",
      [order.id, CANCELLABLE],
    );
    if (!changed.affectedRows) {
      return res.status(409).json({ error: 'The order changed, please reload it' });
    }
    res.json(await loadOrder(order.id));
  } catch (err) {
    next(err);
  }
});

// PUT /api/orders/:id/rating  { stars: 1-5, comment? }
// Rates the pharmacy for a completed order. Sending it again changes the rating.
router.put('/:id/rating', async (req, res, next) => {
  try {
    const order = await myOrder(req, res);
    if (!order) return;
    if (order.status !== 'completed') {
      return res.status(409).json({ error: 'You can only rate an order that is completed' });
    }
    const { stars, comment } = req.body || {};
    if (!Number.isInteger(stars) || stars < 1 || stars > 5) {
      return res.status(400).json({ error: 'stars must be a whole number from 1 to 5' });
    }
    const text = typeof comment === 'string' && comment.trim() ? comment.trim().slice(0, 500) : null;

    const created = !order.rating;
    await pool.query(
      `INSERT INTO ratings (order_id, user_id, pharmacy_id, stars, comment) VALUES (?, ?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE stars = VALUES(stars), comment = VALUES(comment)`,
      [order.id, req.user.id, order.pharmacyId, stars, text],
    );
    res.status(created ? 201 : 200).json((await loadOrder(order.id)).rating);
  } catch (err) {
    next(err);
  }
});

// GET /api/orders/:id/rating
router.get('/:id/rating', async (req, res, next) => {
  try {
    const order = await myOrder(req, res);
    if (!order) return;
    if (!order.rating) return res.status(404).json({ error: 'This order has not been rated' });
    res.json(order.rating);
  } catch (err) {
    next(err);
  }
});

// DELETE /api/orders/:id/rating
router.delete('/:id/rating', async (req, res, next) => {
  try {
    const order = await myOrder(req, res);
    if (!order) return;
    if (!order.rating) return res.status(404).json({ error: 'This order has not been rated' });
    await pool.query('DELETE FROM ratings WHERE order_id = ?', [order.id]);
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});

// POST /api/orders/:id/prescription
// multipart/form-data, field "file" (JPG, PNG or PDF, max 5 MB)
router.post('/:id/prescription', (req, res, next) => {
  prescriptionUpload(req, res, async (uploadErr) => {
    if (uploadErr) return next(uploadErr);
    try {
      const order = await myOrder(req, res);
      if (!order) return discard(req.file);
      if (!req.file) return res.status(400).json({ error: 'A "file" field is required' });
      if (order.status !== 'awaiting_prescription') {
        discard(req.file);
        return res.status(409).json({ error: 'This order is not waiting for a prescription' });
      }
      if (order.prescriptions.some((p) => p.status === 'pending')) {
        discard(req.file);
        return res.status(409).json({ error: 'A prescription is already waiting for review' });
      }

      await pool.query(
        `INSERT INTO prescriptions (order_id, user_id, file_name, original_name, mime_type)
         VALUES (?, ?, ?, ?, ?)`,
        [
          order.id,
          req.user.id,
          req.file.filename,
          req.file.originalname.slice(0, 255),
          req.file.mimetype,
        ],
      );
      res.status(201).json(await loadOrder(order.id));
    } catch (err) {
      discard(req.file);
      next(err);
    }
  });
});

module.exports = router;
