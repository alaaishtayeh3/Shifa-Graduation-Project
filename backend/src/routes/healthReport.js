const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const rateLimit = require('../middleware/rateLimit');
const { palestineNow } = require('../services/time');
const report = require('../services/healthReport');
const vaccines = require('../services/vaccines');
const homeBox = require('../services/homeMedicines');
const ai = require('../services/healthAssistant');

const router = Router();
router.use(requireAuth);

async function buildReport(userId, range, today) {
  const [readingRows] = await pool.query(
    `SELECT kind, value, value2, context, DATE_FORMAT(measured_at, '%Y-%m-%dT%H:%i') AS measuredAt
       FROM health_readings
      WHERE user_id = ? AND measured_at >= ? AND measured_at < DATE_ADD(?, INTERVAL 1 DAY)`,
    [userId, range.from, range.to],
  );

  const [scheduleRows] = await pool.query(
    `SELECT id, medicine_name AS name, active,
            DATE_FORMAT(start_date, '%Y-%m-%d') AS startDate, DATE_FORMAT(end_date, '%Y-%m-%d') AS endDate
       FROM medication_schedules
      WHERE user_id = ? AND start_date <= ? AND (end_date IS NULL OR end_date >= ?)`,
    [userId, range.to, range.from],
  );
  let schedules = [];
  let logs = [];
  if (scheduleRows.length) {
    const ids = scheduleRows.map((s) => s.id);
    const [times] = await pool.query(
      `SELECT schedule_id AS scheduleId, TIME_FORMAT(dose_time, '%H:%i') AS time FROM schedule_times WHERE schedule_id IN (?)`,
      [ids],
    );
    schedules = scheduleRows.map((s) => ({
      ...s,
      active: !!s.active,
      times: times.filter((t) => t.scheduleId === s.id).map((t) => t.time),
    }));
    [logs] = await pool.query(
      `SELECT schedule_id AS scheduleId, DATE_FORMAT(dose_date, '%Y-%m-%d') AS date, status
         FROM dose_logs WHERE schedule_id IN (?) AND dose_date BETWEEN ? AND ?`,
      [ids, range.from, range.to],
    );
  }

  // Children's vaccines and the medicine box are shown as they stand today.
  const [children] = await pool.query(
    `SELECT id, DATE_FORMAT(birth_date, '%Y-%m-%d') AS birthDate FROM children WHERE user_id = ?`,
    [userId],
  );
  let overdue = 0;
  let due = 0;
  if (children.length) {
    const [given] = await pool.query(
      `SELECT child_id AS childId, dose_code AS code, DATE_FORMAT(given_on, '%Y-%m-%d') AS givenOn
         FROM child_vaccinations WHERE child_id IN (?)`,
      [children.map((c) => c.id)],
    );
    for (const child of children) {
      const doses = vaccines.buildDoses({
        birthDate: child.birthDate,
        given: new Map(given.filter((g) => g.childId === child.id).map((g) => [g.code, g])),
        today,
      });
      overdue += doses.filter((d) => d.status === 'overdue').length;
      due += doses.filter((d) => d.status === 'due').length;
    }
  }

  const [boxRows] = await pool.query(
    `SELECT DATE_FORMAT(expiry_date, '%Y-%m-%d') AS expiryDate FROM home_medicines WHERE user_id = ?`,
    [userId],
  );
  const statuses = boxRows.map((r) => homeBox.expiryStatus(today, r.expiryDate).status);

  const [[orders]] = await pool.query(
    `SELECT COUNT(*) AS placed, COALESCE(SUM(status = 'completed'), 0) AS completed
       FROM orders WHERE user_id = ? AND created_at >= ? AND created_at < DATE_ADD(?, INTERVAL 1 DAY)`,
    [userId, range.from, range.to],
  );

  const result = {
    month: range.month,
    from: range.from,
    to: range.to,
    complete: range.complete,
    readings: report.summariseReadings(readingRows),
    medicines: report.adherence(schedules, logs, range.from, range.to),
    vaccinations: { children: children.length, overdue, due },
    homeBox: {
      total: statuses.length,
      expired: statuses.filter((s) => s === 'expired').length,
      soon: statuses.filter((s) => s === 'soon').length,
    },
    orders: { placed: Number(orders.placed), completed: Number(orders.completed) },
  };
  result.highlights = report.highlights(result);
  return result;
}

function range(req) {
  const today = palestineNow().date;
  const month = req.method === 'GET' ? req.query.month : req.body?.month;
  return { today, range: report.monthRange(month, today) };
}

// GET /api/health-report?month=2026-12 - the numbers for one month (default: this one).
router.get('/', async (req, res, next) => {
  try {
    const { today, range: r } = range(req);
    if (r.error) return res.status(400).json({ error: r.error });
    res.json(await buildReport(req.user.id, r, today));
  } catch (err) {
    next(err);
  }
});

// POST /api/health-report/summary { month?, language? } - a short written summary.
// With a model it is written by the assistant from the numbers alone (no name, no notes)
// and counts against the assistant's daily limit; without one it is written from rules.
router.post('/summary', rateLimit({ windowMs: 60 * 1000, max: 6 }), async (req, res, next) => {
  try {
    const { today, range: r } = range(req);
    if (r.error) return res.status(400).json({ error: r.error });
    const language = req.body?.language === 'en' ? 'en' : 'ar';
    const data = await buildReport(req.user.id, r, today);
    const nothing = data.highlights.some((h) => h.code === 'nothing_recorded');
    if (nothing || ai.provider() === 'demo') {
      return res.json({ summary: report.summaryText(data, language), ai: false });
    }
    if (!ai.takeQuota(req.user.id)) {
      return res.status(429).json({
        error: 'You have reached today\'s limit for the assistant. Please come back tomorrow.',
      });
    }
    try {
      const answer = await ai.reply({
        quick: true,
        messages: [{ role: 'user', content: language === 'en' ? 'Write my monthly summary.' : 'اكتب ملخصي الشهري.' }],
        language,
        extra: report.modelBrief(data, language),
      });
      if (answer.refused || !answer.reply) throw new Error('No summary');
      res.json({ summary: answer.reply, ai: true });
    } catch (err) {
      // The numbers still deserve a summary when the model is busy or refuses.
      console.error('Health report: the model summary failed:', err.message);
      res.json({ summary: report.summaryText(data, language), ai: false });
    }
  } catch (err) {
    next(err);
  }
});

module.exports = router;
