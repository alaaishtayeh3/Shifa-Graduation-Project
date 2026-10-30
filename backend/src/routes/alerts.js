const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const { palestineNow, toMinutes, daysBetween } = require('../services/time');

const router = Router();

// Running low means fewer than this many days of doses left.
const LOW_SUPPLY_DAYS = 3;
const ENDING_SOON_DAYS = 3;

const SEVERITY_ORDER = { urgent: 0, warning: 1, info: 2 };

// GET /api/alerts
// Things the logged-in patient should act on. The app turns the `type` into a message.
//   out_of_supply  no doses left            (urgent)
//   low_supply     only a few days left     (warning)  daysLeft
//   missed_dose    a dose from earlier today that was not marked (warning)  time
//   course_ending  the course ends soon     (info)     daysLeft
router.get('/', requireAuth, async (req, res, next) => {
  try {
    const now = palestineNow();
    const [schedules] = await pool.query(
      `SELECT id, medicine_name AS medicineName, doses_remaining AS dosesRemaining,
              DATE_FORMAT(end_date, '%Y-%m-%d') AS endDate
         FROM medication_schedules
        WHERE user_id = ? AND active AND start_date <= ? AND (end_date IS NULL OR end_date >= ?)`,
      [req.user.id, now.date, now.date],
    );
    if (!schedules.length) return res.json([]);

    const ids = schedules.map((s) => s.id);
    const [times] = await pool.query(
      `SELECT schedule_id AS scheduleId, TIME_FORMAT(dose_time, '%H:%i') AS time
         FROM schedule_times WHERE schedule_id IN (?)`,
      [ids],
    );
    const [logs] = await pool.query(
      `SELECT schedule_id AS scheduleId, TIME_FORMAT(dose_time, '%H:%i') AS time
         FROM dose_logs WHERE dose_date = ? AND schedule_id IN (?)`,
      [now.date, ids],
    );

    const alerts = [];
    for (const s of schedules) {
      const base = { scheduleId: s.id, medicineName: s.medicineName };
      const scheduleTimes = times.filter((t) => t.scheduleId === s.id).map((t) => t.time);
      const perDay = Math.max(1, scheduleTimes.length);

      if (s.dosesRemaining !== null) {
        if (s.dosesRemaining === 0) {
          alerts.push({ ...base, type: 'out_of_supply', severity: 'urgent' });
        } else if (s.dosesRemaining <= perDay * LOW_SUPPLY_DAYS) {
          alerts.push({
            ...base,
            type: 'low_supply',
            severity: 'warning',
            dosesRemaining: s.dosesRemaining,
            daysLeft: Math.ceil(s.dosesRemaining / perDay),
          });
        }
      }
      if (s.endDate) {
        const daysLeft = daysBetween(now.date, s.endDate);
        if (daysLeft <= ENDING_SOON_DAYS) {
          alerts.push({ ...base, type: 'course_ending', severity: 'info', daysLeft });
        }
      }
      for (const time of scheduleTimes) {
        const logged = logs.some((l) => l.scheduleId === s.id && l.time === time);
        if (!logged && toMinutes(time) < now.minutes) {
          alerts.push({ ...base, type: 'missed_dose', severity: 'warning', time });
        }
      }
    }
    alerts.sort((a, b) => SEVERITY_ORDER[a.severity] - SEVERITY_ORDER[b.severity]);
    res.json(alerts);
  } catch (err) {
    next(err);
  }
});

module.exports = router;
