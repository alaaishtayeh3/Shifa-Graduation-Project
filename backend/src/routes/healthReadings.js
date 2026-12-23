const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const { palestineNow, addDays } = require('../services/time');
const readings = require('../services/healthReadings');

const router = Router();
router.use(requireAuth);

function now() {
  const { date, minutes } = palestineNow();
  const pad = (n) => String(n).padStart(2, '0');
  return { date, time: `${pad(Math.floor(minutes / 60))}:${pad(minutes % 60)}` };
}

const COLUMNS = `id, kind, value, value2, context, note,
  DATE_FORMAT(measured_at, '%Y-%m-%dT%H:%i') AS measuredAt`;

function row(r) {
  const value = Number(r.value);
  const value2 = r.value2 === null ? null : Number(r.value2);
  return {
    id: r.id,
    kind: r.kind,
    value,
    value2,
    context: r.context,
    note: r.note,
    measuredAt: r.measuredAt,
    level: readings.level(r.kind, value, value2, r.context),
  };
}

// GET /api/health-readings?kind=glucose&days=90
// Mine, newest first, with the latest reading and the average of each kind.
router.get('/', async (req, res, next) => {
  try {
    const kind = req.query.kind;
    if (kind !== undefined && !readings.KINDS.includes(kind)) {
      return res.status(400).json({ error: `kind must be one of: ${readings.KINDS.join(', ')}` });
    }
    const days = Math.min(Math.max(Number.parseInt(req.query.days, 10) || 90, 1), 730);
    const from = addDays(now().date, -days + 1);
    const [rows] = await pool.query(
      `SELECT ${COLUMNS} FROM health_readings
        WHERE user_id = ? AND measured_at >= ? ${kind ? 'AND kind = ?' : ''}
        ORDER BY measured_at DESC, id DESC`,
      kind ? [req.user.id, from, kind] : [req.user.id, from],
    );
    const items = rows.map(row);
    const summary = {};
    for (const k of readings.KINDS) {
      const ofKind = items.filter((i) => i.kind === k);
      if (!ofKind.length) continue;
      const average = (pick) => Math.round((ofKind.reduce((s, i) => s + pick(i), 0) / ofKind.length) * 10) / 10;
      summary[k] = {
        count: ofKind.length,
        latest: ofKind[0],
        average: average((i) => i.value),
        average2: k === 'blood_pressure' ? average((i) => i.value2) : null,
        outOfRange: ofKind.filter((i) => i.level && i.level !== 'normal').length,
      };
    }
    res.json({ days, items, summary });
  } catch (err) {
    next(err);
  }
});

// POST /api/health-readings { kind, value, value2?, context?, note?, measuredAt? }
router.post('/', async (req, res, next) => {
  try {
    const { error, values } = readings.validate(req.body, now());
    if (error) return res.status(400).json({ error });
    const [[{ n }]] = await pool.query('SELECT COUNT(*) AS n FROM health_readings WHERE user_id = ?', [req.user.id]);
    if (n >= readings.MAX_PER_USER) {
      return res.status(409).json({ error: `You can keep up to ${readings.MAX_PER_USER} readings` });
    }
    const [result] = await pool.query(
      `INSERT INTO health_readings (user_id, kind, value, value2, context, note, measured_at)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
      [req.user.id, values.kind, values.value, values.value2, values.context, values.note, values.measuredAt],
    );
    const [created] = await pool.query(`SELECT ${COLUMNS} FROM health_readings WHERE id = ?`, [result.insertId]);
    res.status(201).json(row(created[0]));
  } catch (err) {
    next(err);
  }
});

// DELETE /api/health-readings/:id
router.delete('/:id', async (req, res, next) => {
  try {
    const [result] = await pool.query('DELETE FROM health_readings WHERE id = ? AND user_id = ?', [
      Number(req.params.id) || 0,
      req.user.id,
    ]);
    if (!result.affectedRows) return res.status(404).json({ error: 'Reading not found' });
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});

module.exports = router;
