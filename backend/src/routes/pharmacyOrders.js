const { Router } = require('express');

const pool = require('../config/db');
const { loadOrder } = require('../services/orders');
const { awardPoints } = require('../services/rewards');

// Mounted under /api/pharmacy-admin/orders, after the middleware that
// authenticates the admin and sets req.pharmacy.
const router = Router();

const STATUSES = [
  'awaiting_prescription',
  'pending',
  'confirmed',
  'preparing',
  'ready',
  'out_for_delivery',
  'completed',
  'rejected',
  'cancelled',
];

function nextStatuses(order) {
  switch (order.status) {
    case 'pending':
      return ['confirmed', 'rejected'];
    case 'awaiting_prescription':
      return ['rejected'];
    case 'confirmed':
      return ['preparing', 'rejected'];
    case 'preparing':
      return [order.fulfillment === 'delivery' ? 'out_for_delivery' : 'ready'];
    case 'ready':
    case 'out_for_delivery':
      return ['completed'];
    default:
      return [];
  }
}

// Loads an order of this pharmacy or answers 404.
async function pharmacyOrder(req, res) {
  const order = await loadOrder(req.params.id);
  if (!order || order.pharmacyId !== req.pharmacy.id) {
    res.status(404).json({ error: 'Order not found' });
    return null;
  }
  return order;
}

function withActions(order) {
  return { ...order, nextStatuses: nextStatuses(order) };
}

// GET /api/pharmacy-admin/orders?status=pending
router.get('/', async (req, res, next) => {
  try {
    const { status } = req.query;
    if (status && !STATUSES.includes(status)) {
      return res.status(400).json({ error: `status must be one of: ${STATUSES.join(', ')}` });
    }
    const [rows] = await pool.query(
      `SELECT o.id, o.status, o.fulfillment, o.total, o.created_at AS createdAt,
              u.name AS customerName,
              (SELECT COUNT(*) FROM order_items oi WHERE oi.order_id = o.id) AS itemCount,
              (SELECT COUNT(*) FROM prescriptions pr
                WHERE pr.order_id = o.id AND pr.status = 'pending') AS pendingPrescriptions
         FROM orders o JOIN users u ON u.id = o.user_id
        WHERE o.pharmacy_id = ? AND (? IS NULL OR o.status = ?)
        ORDER BY o.id DESC`,
      [req.pharmacy.id, status || null, status || null],
    );
    res.json(rows.map((r) => ({ ...r, total: Number(r.total) })));
  } catch (err) {
    next(err);
  }
});

// GET /api/pharmacy-admin/orders/:id
router.get('/:id', async (req, res, next) => {
  try {
    const order = await pharmacyOrder(req, res);
    if (order) res.json(withActions(order));
  } catch (err) {
    next(err);
  }
});

// PATCH /api/pharmacy-admin/orders/:id/status  { status }
router.patch('/:id/status', async (req, res, next) => {
  try {
    const order = await pharmacyOrder(req, res);
    if (!order) return;
    const { status } = req.body || {};
    const allowed = nextStatuses(order);
    if (!allowed.includes(status)) {
      return res.status(409).json({
        error: `Cannot move an order from ${order.status} to ${status}`,
        allowed,
      });
    }
    // Counted stock is taken when the pharmacy confirms and given back if it then
    // rejects the order. Medicines without a quantity are not counted.
    const takesStock = status === 'confirmed';
    const returnsStock = status === 'rejected' && ['confirmed', 'preparing'].includes(order.status);

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();
      if (takesStock || returnsStock) {
        for (const item of order.items) {
          const [rows] = await conn.query(
            'SELECT quantity FROM pharmacy_medicines WHERE pharmacy_id = ? AND medicine_id = ? FOR UPDATE',
            [order.pharmacyId, item.medicineId],
          );
          const quantity = rows.length ? rows[0].quantity : null;
          if (quantity === null) continue;

          if (takesStock && quantity < item.quantity) {
            await conn.rollback();
            return res.status(409).json({
              error: `Only ${quantity} of ${item.name} in stock, the order needs ${item.quantity}`,
            });
          }
          const left = takesStock ? quantity - item.quantity : quantity + item.quantity;
          // Running out makes the medicine unavailable; restocking makes it available again.
          await conn.query(
            `UPDATE pharmacy_medicines SET quantity = ?, available = ?
              WHERE pharmacy_id = ? AND medicine_id = ?`,
            [left, left > 0, order.pharmacyId, item.medicineId],
          );
        }
      }
      await conn.query('UPDATE orders SET status = ? WHERE id = ?', [status, order.id]);
      if (status === 'completed') await awardPoints(order.userId, 'order_completed', order.id, conn);
      await conn.commit();
    } catch (err) {
      await conn.rollback();
      throw err;
    } finally {
      conn.release();
    }
    res.json(withActions(await loadOrder(order.id)));
  } catch (err) {
    next(err);
  }
});

// POST /api/pharmacy-admin/orders/:id/prescriptions/:prescriptionId/review
// { decision: 'approved' | 'rejected', note? }
router.post('/:id/prescriptions/:prescriptionId/review', async (req, res, next) => {
  try {
    const order = await pharmacyOrder(req, res);
    if (!order) return;
    const { decision, note } = req.body || {};
    if (!['approved', 'rejected'].includes(decision)) {
      return res.status(400).json({ error: "decision must be 'approved' or 'rejected'" });
    }
    if (decision === 'rejected' && !(note || '').trim()) {
      return res.status(400).json({ error: 'Please give a reason when rejecting a prescription' });
    }
    const rx = order.prescriptions.find((p) => p.id === Number(req.params.prescriptionId));
    if (!rx) return res.status(404).json({ error: 'Prescription not found' });
    if (rx.status !== 'pending') {
      return res.status(409).json({ error: 'This prescription was already reviewed' });
    }

    await pool.query(
      `UPDATE prescriptions SET status = ?, review_note = ?, reviewed_by = ?, reviewed_at = NOW()
        WHERE id = ?`,
      [decision, note ? String(note).slice(0, 500) : null, req.user.id, rx.id],
    );
    // An approved prescription releases the order to the normal flow.
    if (decision === 'approved' && order.status === 'awaiting_prescription') {
      await pool.query("UPDATE orders SET status = 'pending' WHERE id = ?", [order.id]);
    }
    res.json(withActions(await loadOrder(order.id)));
  } catch (err) {
    next(err);
  }
});

module.exports = router;
