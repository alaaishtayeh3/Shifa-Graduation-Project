const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const { palestineNow, isValidDate } = require('../services/time');
const vaccines = require('../services/vaccines');
const ai = require('../services/healthAssistant');
const vaccineAssistant = require('../services/vaccineAssistant');
const rateLimit = require('../middleware/rateLimit');

const router = Router();

router.use(requireAuth);

const MAX_CHILDREN = 10;
const MAX_AGE_YEARS = 18;

const CHILD_COLUMNS = `id, name, DATE_FORMAT(birth_date, '%Y-%m-%d') AS birthDate, sex`;

async function findChild(userId, id) {
  const [rows] = await pool.query(
    `SELECT ${CHILD_COLUMNS} FROM children WHERE id = ? AND user_id = ?`,
    [id, userId],
  );
  return rows[0] || null;
}

async function loadGiven(childId) {
  const [rows] = await pool.query(
    `SELECT dose_code AS code, DATE_FORMAT(given_on, '%Y-%m-%d') AS givenOn, note
       FROM child_vaccinations WHERE child_id = ?`,
    [childId],
  );
  return new Map(rows.map((r) => [r.code, r]));
}

async function dosesOf(child) {
  return vaccines.buildDoses({
    birthDate: child.birthDate,
    given: await loadGiven(child.id),
    today: palestineNow().date,
  });
}

// GET /api/children - every child of the signed-in user, with a vaccination summary.
router.get('/', async (req, res, next) => {
  try {
    const [children] = await pool.query(
      `SELECT ${CHILD_COLUMNS} FROM children WHERE user_id = ? ORDER BY birth_date DESC, id`,
      [req.user.id],
    );
    const result = [];
    for (const child of children) {
      result.push({ ...child, summary: vaccines.summarize(await dosesOf(child)) });
    }
    res.json(result);
  } catch (err) {
    next(err);
  }
});

// POST /api/children { name, birthDate, sex? }
router.post('/', async (req, res, next) => {
  try {
    const { name, birthDate, sex = null } = req.body || {};
    if (typeof name !== 'string' || !name.trim() || name.trim().length > 100) {
      return res.status(400).json({ error: 'name is required (up to 100 characters)' });
    }
    if (!isValidDate(birthDate)) {
      return res.status(400).json({ error: 'birthDate must look like 2026-01-31' });
    }
    const today = palestineNow().date;
    if (birthDate > today) return res.status(400).json({ error: 'birthDate cannot be in the future' });
    if (birthDate < vaccines.addMonths(today, -12 * MAX_AGE_YEARS)) {
      return res.status(400).json({ error: `birthDate must be within the last ${MAX_AGE_YEARS} years` });
    }
    if (sex !== null && !['female', 'male'].includes(sex)) {
      return res.status(400).json({ error: 'sex must be female, male or left out' });
    }
    const [[{ count }]] = await pool.query(
      'SELECT COUNT(*) AS count FROM children WHERE user_id = ?',
      [req.user.id],
    );
    if (count >= MAX_CHILDREN) {
      return res.status(409).json({ error: `You can add up to ${MAX_CHILDREN} children` });
    }
    const [result] = await pool.query(
      'INSERT INTO children (user_id, name, birth_date, sex) VALUES (?, ?, ?, ?)',
      [req.user.id, name.trim(), birthDate, sex],
    );
    const child = await findChild(req.user.id, result.insertId);
    res.status(201).json({ ...child, summary: vaccines.summarize(await dosesOf(child)) });
  } catch (err) {
    next(err);
  }
});

// DELETE /api/children/:id - the child's vaccination records go with it.
router.delete('/:id', async (req, res, next) => {
  try {
    const [result] = await pool.query('DELETE FROM children WHERE id = ? AND user_id = ?', [
      Number(req.params.id) || 0,
      req.user.id,
    ]);
    if (!result.affectedRows) return res.status(404).json({ error: 'Child not found' });
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});

// GET /api/children/:id/vaccinations - the whole schedule with each dose's status.
router.get('/:id/vaccinations', async (req, res, next) => {
  try {
    const child = await findChild(req.user.id, Number(req.params.id) || 0);
    if (!child) return res.status(404).json({ error: 'Child not found' });
    const doses = await dosesOf(child);
    res.json({ child, source: vaccines.source, summary: vaccines.summarize(doses), doses });
  } catch (err) {
    next(err);
  }
});

// POST /api/children/:id/assistant { messages, language } - the vaccine assistant for one child.
// Same rules, demo mode and daily limit as the health assistant chat.
router.post('/:id/assistant', rateLimit({ windowMs: 60 * 1000, max: 12 }), async (req, res, next) => {
  try {
    const child = await findChild(req.user.id, Number(req.params.id) || 0);
    if (!child) return res.status(404).json({ error: 'Child not found' });
    const checked = ai.validateMessages(req.body && req.body.messages);
    if (checked.error) return res.status(400).json({ error: checked.error });
    const language = req.body.language === 'en' ? 'en' : 'ar';

    // Emergencies are answered for free and never count against the daily limit.
    const last = checked.messages[checked.messages.length - 1].content;
    if (!ai.detectEmergency(last) && !ai.takeQuota(req.user.id)) {
      return res.status(429).json({
        error: 'You have reached today\'s limit for the assistant. Please come back tomorrow, or ask a pharmacist.',
      });
    }
    const today = palestineNow().date;
    const extra = vaccineAssistant.buildContext({
      child,
      doses: await dosesOf(child),
      today,
      source: vaccines.source,
    });
    res.json(await ai.reply({ messages: checked.messages, language, extra }));
  } catch (err) {
    if (err instanceof ai.AssistantError) return res.status(err.status).json({ error: err.message });
    next(err);
  }
});

// PUT /api/children/:id/vaccinations/:code { givenOn, note? } - marks a dose as given.
router.put('/:id/vaccinations/:code', async (req, res, next) => {
  try {
    const child = await findChild(req.user.id, Number(req.params.id) || 0);
    if (!child) return res.status(404).json({ error: 'Child not found' });
    const { code } = req.params;
    if (!vaccines.isKnownDose(code)) return res.status(404).json({ error: 'Unknown vaccine dose' });

    const { givenOn, note = null } = req.body || {};
    if (!isValidDate(givenOn)) return res.status(400).json({ error: 'givenOn must look like 2026-01-31' });
    if (givenOn < child.birthDate) {
      return res.status(400).json({ error: 'givenOn cannot be before the child was born' });
    }
    if (givenOn > palestineNow().date) {
      return res.status(400).json({ error: 'givenOn cannot be in the future' });
    }
    if (note !== null && (typeof note !== 'string' || note.length > 255)) {
      return res.status(400).json({ error: 'note must be text up to 255 characters' });
    }
    await pool.query(
      `INSERT INTO child_vaccinations (child_id, dose_code, given_on, note) VALUES (?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE given_on = VALUES(given_on), note = VALUES(note)`,
      [child.id, code, givenOn, note && note.trim() ? note.trim() : null],
    );
    const doses = await dosesOf(child);
    res.json({ dose: doses.find((d) => d.code === code), summary: vaccines.summarize(doses) });
  } catch (err) {
    next(err);
  }
});

// DELETE /api/children/:id/vaccinations/:code - undoes "given".
router.delete('/:id/vaccinations/:code', async (req, res, next) => {
  try {
    const child = await findChild(req.user.id, Number(req.params.id) || 0);
    if (!child) return res.status(404).json({ error: 'Child not found' });
    await pool.query('DELETE FROM child_vaccinations WHERE child_id = ? AND dose_code = ?', [
      child.id,
      req.params.code,
    ]);
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});

module.exports = router;
