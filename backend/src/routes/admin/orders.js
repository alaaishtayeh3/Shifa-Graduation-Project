// Platform administrator: seeing every order and cancelling one that is stuck.
const { Router } = require('express');

const pool = require('../../config/db');
const { record } = require('../../services/audit');
const { handle, text, positiveId, transaction } = require('../../services/http');
const { loadOrder, moveStock } = require('../../services/orders');

const router = Router();

const STATUSES = ['awaiting_prescription', 'pending', 'confirmed', 'preparing',
  'ready', 'out_for_delivery', 'completed', 'rejected', 'cancelled'];
const FINISHED = ['completed', 'rejected', 'cancelled'];
// Stock was already taken from the pharmacy in these states.
const STOCK_TAKEN = ['confirmed', 'preparing', 'ready', 'out_for_delivery'];

// GET /orders?status=&search=   newest 200; search matches number, patient or pharmacy
router.get('/orders', handle(async (req, res) => {
  const status = req.query.status || '';
  if (status && !STATUSES.includes(status)) {
    return res.status(400).json({ error: `status must be one of: ${STATUSES.join(', ')}` });
  }
  const search = String(req.query.search || '').trim();
  const like = `%${search}%`;
  const [rows] = await pool.query(
    `SELECT o.id, o.status, o.fulfillment, o.total, o.created_at AS createdAt,
            u.name AS customerName, p.name AS pharmacyName,
            (SELECT COUNT(*) FROM order_items oi WHERE oi.order_id = o.id) AS itemCount
       FROM orders o
       JOIN users u ON u.id = o.user_id
       JOIN pharmacies p ON p.id = o.pharmacy_id
      WHERE (? = '' OR o.status = ?)
        AND (? = '' OR o.id = ? OR u.name LIKE ? OR p.name LIKE ?)
      ORDER BY o.id DESC LIMIT 200`,
    [status, status, search, positiveId(search.replace('#', '')) || 0, like, like],
  );
  res.json(rows.map((r) => ({ ...r, total: Number(r.total) })));
}));

// Prescriptions are between the patient and the pharmacy: only their state is shown.
function forPlatform(order) {
  return {
    ...order,
    prescriptions: order.prescriptions.map((p) => ({ id: p.id, status: p.status })),
  };
}

// GET /orders/:id
router.get('/orders/:id', handle(async (req, res) => {
  const order = await loadOrder(positiveId(req.params.id) || 0);
  if (!order) return res.status(404).json({ error: 'Order not found' });
  res.json(forPlatform(order));
}));

// POST /orders/:id/cancel  { reason }
router.post('/orders/:id/cancel', handle(async (req, res) => {
  const reason = text(req.body?.reason, 255);
  if (!reason) return res.status(400).json({ error: 'Please give a reason' });
  const order = await loadOrder(positiveId(req.params.id) || 0);
  if (!order) return res.status(404).json({ error: 'Order not found' });

  await transaction(pool, res, async (conn) => {
    const [[current]] = await conn.query('SELECT status FROM orders WHERE id = ? FOR UPDATE', [order.id]);
    if (FINISHED.includes(current.status)) return [409, { error: `An order that is ${current.status} cannot be cancelled` }];
    if (STOCK_TAKEN.includes(current.status)) await moveStock(conn, order, 1);
    await conn.query("UPDATE orders SET status = 'cancelled', cancel_reason = ? WHERE id = ?", [reason, order.id]);
    await record(req, { category: 'orders', action: 'order_cancelled', target: `#${order.id} · ${order.pharmacyName}` }, conn);
    return [200, { ...forPlatform(order), status: 'cancelled', cancelReason: reason }];
  });
}));

module.exports = router;
