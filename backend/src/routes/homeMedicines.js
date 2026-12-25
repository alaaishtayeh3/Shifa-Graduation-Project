const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const { palestineNow, daysBetween } = require('../services/time');
const home = require('../services/homeMedicines');

const router = Router();
router.use(requireAuth);

const COLUMNS = `id, name, strength, quantity, notes,
  DATE_FORMAT(expiry_date, '%Y-%m-%d') AS expiryDate`;

function row(r, today) {
  const { status, daysLeft } = home.expiryStatus(today, r.expiryDate);
  return {
    id: r.id,
    name: r.name,
    strength: r.strength,
    quantity: r.quantity,
    notes: r.notes,
    expiryDate: r.expiryDate,
    status,
    daysLeft,
    // Only a medicine that is still good can be offered for donation.
    donatable: status !== 'expired',
  };
}

// The dates a person can sensibly record: up to ten years ago, up to twenty ahead.
function plausible(date, today) {
  const days = daysBetween(today, date);
  return days >= -3650 && days <= 7300;
}

// GET /api/home-medicines - mine, the soonest to expire first, with a summary.
router.get('/', async (req, res, next) => {
  try {
    const today = palestineNow().date;
    const [rows] = await pool.query(
      `SELECT ${COLUMNS} FROM home_medicines WHERE user_id = ? ORDER BY expiry_date, id`,
      [req.user.id],
    );
    const items = rows.map((r) => row(r, today));
    res.json({
      items,
      summary: {
        total: items.length,
        expired: items.filter((i) => i.status === 'expired').length,
        soon: items.filter((i) => i.status === 'soon').length,
      },
    });
  } catch (err) {
    next(err);
  }
});

// POST /api/home-medicines { name, expiryDate, strength?, quantity?, notes? }
router.post('/', async (req, res, next) => {
  try {
    const { error, values } = home.validate(req.body);
    if (error) return res.status(400).json({ error });
    const today = palestineNow().date;
    if (!plausible(values.expiryDate, today)) return res.status(400).json({ error: 'expiryDate is not a realistic date' });
    const [[{ n }]] = await pool.query('SELECT COUNT(*) AS n FROM home_medicines WHERE user_id = ?', [req.user.id]);
    if (n >= home.MAX_PER_USER) {
      return res.status(409).json({ error: `You can keep up to ${home.MAX_PER_USER} medicines in the box` });
    }
    const [result] = await pool.query(
      `INSERT INTO home_medicines (user_id, name, strength, quantity, expiry_date, notes)
       VALUES (?, ?, ?, ?, ?, ?)`,
      [req.user.id, values.name, values.strength, values.quantity, values.expiryDate, values.notes],
    );
    const [created] = await pool.query(`SELECT ${COLUMNS} FROM home_medicines WHERE id = ?`, [result.insertId]);
    res.status(201).json(row(created[0], today));
  } catch (err) {
    next(err);
  }
});

// PUT /api/home-medicines/:id - the same fields as creating.
router.put('/:id', async (req, res, next) => {
  try {
    const { error, values } = home.validate(req.body);
    if (error) return res.status(400).json({ error });
    const today = palestineNow().date;
    if (!plausible(values.expiryDate, today)) return res.status(400).json({ error: 'expiryDate is not a realistic date' });
    const [result] = await pool.query(
      `UPDATE home_medicines SET name = ?, strength = ?, quantity = ?, expiry_date = ?, notes = ?
        WHERE id = ? AND user_id = ?`,
      [values.name, values.strength, values.quantity, values.expiryDate, values.notes, Number(req.params.id) || 0, req.user.id],
    );
    if (!result.affectedRows) return res.status(404).json({ error: 'Medicine not found' });
    const [updated] = await pool.query(`SELECT ${COLUMNS} FROM home_medicines WHERE id = ?`, [Number(req.params.id)]);
    res.json(row(updated[0], today));
  } catch (err) {
    next(err);
  }
});

// DELETE /api/home-medicines/:id
router.delete('/:id', async (req, res, next) => {
  try {
    const [result] = await pool.query('DELETE FROM home_medicines WHERE id = ? AND user_id = ?', [
      Number(req.params.id) || 0,
      req.user.id,
    ]);
    if (!result.affectedRows) return res.status(404).json({ error: 'Medicine not found' });
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});

module.exports = router;
