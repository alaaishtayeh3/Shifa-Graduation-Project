// A patient's complaints to the platform.
const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth, requireRole } = require('../middleware/auth');
const { handle, text, positiveId } = require('../services/http');

const router = Router();

router.use(requireAuth, requireRole('patient'));

const MINE = `
  SELECT c.id, c.subject, c.body, c.status, c.reply, c.order_id AS orderId,
         c.created_at AS createdAt, p.name AS pharmacyName
    FROM complaints c LEFT JOIN pharmacies p ON p.id = c.pharmacy_id`;

router.get('/', handle(async (req, res) => {
  const [rows] = await pool.query(`${MINE} WHERE c.user_id = ? ORDER BY c.id DESC`, [req.user.id]);
  res.json(rows);
}));

// POST /api/complaints  { subject, body, orderId? }
router.post('/', handle(async (req, res) => {
  const subject = text(req.body?.subject, 120);
  const body = text(req.body?.body, 1000);
  if (!subject || !body) return res.status(400).json({ error: 'subject and body are required' });

  let orderId = null;
  let pharmacyId = null;
  if (req.body.orderId !== undefined && req.body.orderId !== null) {
    const [orders] = await pool.query(
      'SELECT id, pharmacy_id AS pharmacyId FROM orders WHERE id = ? AND user_id = ?',
      [positiveId(req.body.orderId) || 0, req.user.id],
    );
    if (!orders.length) return res.status(404).json({ error: 'Order not found' });
    ({ id: orderId, pharmacyId } = orders[0]);
  }

  const [[waiting]] = await pool.query(
    "SELECT COUNT(*) AS count FROM complaints WHERE user_id = ? AND status <> 'closed'",
    [req.user.id],
  );
  if (waiting.count >= 10) {
    return res.status(409).json({ error: 'You already have 10 open complaints; wait for an answer first' });
  }
  const [r] = await pool.query(
    'INSERT INTO complaints (user_id, order_id, pharmacy_id, subject, body) VALUES (?, ?, ?, ?, ?)',
    [req.user.id, orderId, pharmacyId, subject, body],
  );
  const [rows] = await pool.query(`${MINE} WHERE c.id = ?`, [r.insertId]);
  res.status(201).json(rows[0]);
}));

module.exports = router;
