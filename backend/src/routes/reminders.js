const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const { palestineNow, toMinutes, isValidTime, isValidDate } = require('../services/time');

const router = Router();

router.use(requireAuth);

const SCHEDULE_COLUMNS = `id, medicine_id AS medicineId, medicine_name AS medicineName, dosage,
  DATE_FORMAT(start_date, '%Y-%m-%d') AS startDate,
  DATE_FORMAT(end_date, '%Y-%m-%d') AS endDate,
  doses_remaining AS dosesRemaining, notes, active`;

// Schedules of one user (optionally a single one), each with its dose times.
async function loadSchedules(userId, { id = null, activeOnly = false } = {}) {
  const [schedules] = await pool.query(
    `SELECT ${SCHEDULE_COLUMNS} FROM medication_schedules
      WHERE user_id = ? AND (? IS NULL OR id = ?) AND (? = 0 OR active)
      ORDER BY id DESC`,
    [userId, id, id, activeOnly ? 1 : 0],
  );
  if (!schedules.length) return [];
  const [times] = await pool.query(
    `SELECT schedule_id AS scheduleId, TIME_FORMAT(dose_time, '%H:%i') AS time
       FROM schedule_times WHERE schedule_id IN (?) ORDER BY dose_time`,
    [schedules.map((s) => s.id)],
  );
  return schedules.map((s) => ({
    ...s,
    active: !!s.active,
    times: times.filter((t) => t.scheduleId === s.id).map((t) => t.time),
  }));
}

// Checks the fields that are present in `body`. Returns { error } or { values }.
function validate(body, { creating }) {
  const v = {};
  const bad = (error) => ({ error });

  if ('medicineId' in body && body.medicineId !== null) {
    if (!Number.isInteger(body.medicineId)) return bad('medicineId must be a number or null');
    v.medicineId = body.medicineId;
  }
  if ('medicineName' in body) {
    if (typeof body.medicineName !== 'string' || !body.medicineName.trim()) {
      return bad('medicineName cannot be empty');
    }
    v.medicineName = body.medicineName.trim().slice(0, 160);
  }
  if ('dosage' in body) {
    v.dosage = body.dosage === null ? null : String(body.dosage).trim().slice(0, 100);
  }
  if ('times' in body || creating) {
    const times = body.times;
    if (
      !Array.isArray(times) ||
      times.length < 1 ||
      times.length > 8 ||
      !times.every(isValidTime) ||
      new Set(times).size !== times.length
    ) {
      return bad('times must be 1 to 8 different values like "08:00"');
    }
    v.times = [...times].sort();
  }
  for (const field of ['startDate', 'endDate']) {
    if (field in body && body[field] !== null) {
      if (!isValidDate(body[field])) return bad(`${field} must look like 2026-01-31`);
      v[field] = body[field];
    } else if (field in body) {
      v[field] = null;
    }
  }
  if ('dosesRemaining' in body) {
    const n = body.dosesRemaining;
    if (n !== null && (!Number.isInteger(n) || n < 0 || n > 10000)) {
      return bad('dosesRemaining must be a whole number from 0, or null');
    }
    v.dosesRemaining = n;
  }
  if ('notes' in body) {
    v.notes = body.notes === null ? null : String(body.notes).trim().slice(0, 500);
  }
  if ('active' in body) {
    if (typeof body.active !== 'boolean') return bad('active must be true or false');
    v.active = body.active;
  }
  return { values: v };
}

// POST /api/reminders
// { medicineId? | medicineName, dosage?, times: ["08:00", "20:00"], startDate?, endDate?,
//   dosesRemaining?, notes? }
router.post('/', async (req, res, next) => {
  try {
    const { values: v, error } = validate(req.body || {}, { creating: true });
    if (error) return res.status(400).json({ error });

    if (v.medicineId) {
      const [med] = await pool.query('SELECT name FROM medicines WHERE id = ?', [v.medicineId]);
      if (!med.length) return res.status(404).json({ error: 'Medicine not found' });
      v.medicineName = v.medicineName || med[0].name;
    }
    if (!v.medicineName) {
      return res.status(400).json({ error: 'Send a medicineId or a medicineName' });
    }
    v.startDate = v.startDate || palestineNow().date;
    if (v.endDate && v.endDate < v.startDate) {
      return res.status(400).json({ error: 'endDate cannot be before startDate' });
    }

    const conn = await pool.getConnection();
    let id;
    try {
      await conn.beginTransaction();
      const [r] = await conn.query(
        `INSERT INTO medication_schedules
           (user_id, medicine_id, medicine_name, dosage, start_date, end_date, doses_remaining, notes)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
        [
          req.user.id,
          v.medicineId || null,
          v.medicineName,
          v.dosage ?? null,
          v.startDate,
          v.endDate ?? null,
          v.dosesRemaining ?? null,
          v.notes ?? null,
        ],
      );
      id = r.insertId;
      for (const time of v.times) {
        await conn.query('INSERT INTO schedule_times (schedule_id, dose_time) VALUES (?, ?)', [id, time]);
      }
      await conn.commit();
    } catch (err) {
      await conn.rollback();
      throw err;
    } finally {
      conn.release();
    }
    res.status(201).json((await loadSchedules(req.user.id, { id }))[0]);
  } catch (err) {
    next(err);
  }
});

// GET /api/reminders?active=true
router.get('/', async (req, res, next) => {
  try {
    res.json(await loadSchedules(req.user.id, { activeOnly: req.query.active === 'true' }));
  } catch (err) {
    next(err);
  }
});

// GET /api/reminders/today?date=2026-01-31
// Every dose due on that day (default: today in Palestine) with its status.
router.get('/today', async (req, res, next) => {
  try {
    const now = palestineNow();
    const date = req.query.date || now.date;
    if (!isValidDate(date)) return res.status(400).json({ error: 'date must look like 2026-01-31' });

    const schedules = (await loadSchedules(req.user.id, { activeOnly: true })).filter(
      (s) => s.startDate <= date && (!s.endDate || s.endDate >= date),
    );
    if (!schedules.length) return res.json({ date, doses: [] });

    const [logs] = await pool.query(
      `SELECT schedule_id AS scheduleId, TIME_FORMAT(dose_time, '%H:%i') AS time, status
         FROM dose_logs WHERE dose_date = ? AND schedule_id IN (?)`,
      [date, schedules.map((s) => s.id)],
    );
    const doses = [];
    for (const s of schedules) {
      for (const time of s.times) {
        const log = logs.find((l) => l.scheduleId === s.id && l.time === time);
        const status = log ? log.status : 'pending';
        const late = date < now.date || (date === now.date && toMinutes(time) < now.minutes);
        doses.push({
          scheduleId: s.id,
          medicineName: s.medicineName,
          dosage: s.dosage,
          time,
          status,
          overdue: status === 'pending' && late,
        });
      }
    }
    doses.sort((a, b) => a.time.localeCompare(b.time) || a.scheduleId - b.scheduleId);
    res.json({ date, doses });
  } catch (err) {
    next(err);
  }
});

// Loads one of my schedules or answers 404.
async function mySchedule(req, res) {
  const [schedule] = await loadSchedules(req.user.id, { id: Number(req.params.id) || -1 });
  if (!schedule) res.status(404).json({ error: 'Reminder not found' });
  return schedule;
}

// GET /api/reminders/:id
router.get('/:id', async (req, res, next) => {
  try {
    const schedule = await mySchedule(req, res);
    if (schedule) res.json(schedule);
  } catch (err) {
    next(err);
  }
});

// PUT /api/reminders/:id  -> change any of the fields from POST, plus active
router.put('/:id', async (req, res, next) => {
  try {
    const current = await mySchedule(req, res);
    if (!current) return;
    const { values: v, error } = validate(req.body || {}, { creating: false });
    if (error) return res.status(400).json({ error });

    const start = v.startDate || current.startDate;
    const end = 'endDate' in v ? v.endDate : current.endDate;
    if (end && end < start) return res.status(400).json({ error: 'endDate cannot be before startDate' });

    const columns = {
      medicine_id: v.medicineId,
      medicine_name: v.medicineName,
      dosage: v.dosage,
      start_date: v.startDate,
      end_date: v.endDate,
      doses_remaining: v.dosesRemaining,
      notes: v.notes,
      active: v.active,
    };
    const changed = Object.entries(columns).filter(([, value]) => value !== undefined);
    if (!changed.length && !v.times) return res.status(400).json({ error: 'Nothing to update' });

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();
      if (changed.length) {
        await conn.query(
          `UPDATE medication_schedules SET ${changed.map(([c]) => `\`${c}\` = ?`).join(', ')} WHERE id = ?`,
          [...changed.map(([, value]) => value), current.id],
        );
      }
      if (v.times) {
        await conn.query('DELETE FROM schedule_times WHERE schedule_id = ?', [current.id]);
        for (const time of v.times) {
          await conn.query('INSERT INTO schedule_times (schedule_id, dose_time) VALUES (?, ?)', [current.id, time]);
        }
      }
      await conn.commit();
    } catch (err) {
      await conn.rollback();
      throw err;
    } finally {
      conn.release();
    }
    res.json((await loadSchedules(req.user.id, { id: current.id }))[0]);
  } catch (err) {
    next(err);
  }
});

// DELETE /api/reminders/:id
router.delete('/:id', async (req, res, next) => {
  try {
    const schedule = await mySchedule(req, res);
    if (!schedule) return;
    await pool.query('DELETE FROM medication_schedules WHERE id = ?', [schedule.id]);
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});

// POST /api/reminders/:id/doses  { time: "08:00", status: "taken"|"skipped", date? }
// Records (or changes) what happened with one dose. Marking a dose as taken uses up one
// of dosesRemaining; changing it back gives it back.
router.post('/:id/doses', async (req, res, next) => {
  try {
    const schedule = await mySchedule(req, res);
    if (!schedule) return;

    const { time, status } = req.body || {};
    const today = palestineNow().date;
    const date = (req.body || {}).date || today;
    if (!['taken', 'skipped'].includes(status)) {
      return res.status(400).json({ error: "status must be 'taken' or 'skipped'" });
    }
    if (!schedule.times.includes(time)) {
      return res.status(400).json({ error: `time must be one of: ${schedule.times.join(', ')}` });
    }
    if (!isValidDate(date) || date > today) {
      return res.status(400).json({ error: 'date must be today or earlier, like 2026-01-31' });
    }
    if (date < schedule.startDate || (schedule.endDate && date > schedule.endDate)) {
      return res.status(400).json({ error: 'date is outside this reminder\'s period' });
    }

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();
      const [existing] = await conn.query(
        'SELECT status FROM dose_logs WHERE schedule_id = ? AND dose_date = ? AND dose_time = ? FOR UPDATE',
        [schedule.id, date, time],
      );
      await conn.query(
        `INSERT INTO dose_logs (schedule_id, dose_date, dose_time, status) VALUES (?, ?, ?, ?)
         ON DUPLICATE KEY UPDATE status = VALUES(status), logged_at = CURRENT_TIMESTAMP`,
        [schedule.id, date, time, status],
      );

      const wasTaken = existing.length > 0 && existing[0].status === 'taken';
      const isTaken = status === 'taken';
      if (schedule.dosesRemaining !== null && wasTaken !== isTaken) {
        const next = isTaken ? Math.max(0, schedule.dosesRemaining - 1) : schedule.dosesRemaining + 1;
        await conn.query('UPDATE medication_schedules SET doses_remaining = ? WHERE id = ?', [next, schedule.id]);
      }
      await conn.commit();
    } catch (err) {
      await conn.rollback();
      throw err;
    } finally {
      conn.release();
    }
    res.json({ date, time, status, reminder: await mySchedule(req, res) });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
