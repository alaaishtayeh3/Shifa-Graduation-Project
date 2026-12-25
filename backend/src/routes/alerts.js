const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const { palestineNow, toMinutes, daysBetween } = require('../services/time');
const { stockFor } = require('../services/availability');
const { SOON_DAYS, expiryStatus } = require('../services/homeMedicines');
const vaccines = require('../services/vaccines');

const router = Router();

// Running low means fewer than this many days of doses left.
const LOW_SUPPLY_DAYS = 3;
const ENDING_SOON_DAYS = 3;

const SEVERITY_ORDER = { urgent: 0, warning: 1, info: 2 };

// Alerts about the medicines kept at home and the ones a person is waiting for.
async function addHomeAndWatchAlerts(userId, today, alerts) {
  const [home] = await pool.query(
    `SELECT id, name, DATE_FORMAT(expiry_date, '%Y-%m-%d') AS expiryDate
       FROM home_medicines WHERE user_id = ? AND expiry_date <= DATE_ADD(?, INTERVAL ? DAY)`,
    [userId, today, SOON_DAYS],
  );
  for (const m of home) {
    const { status, daysLeft } = expiryStatus(today, m.expiryDate);
    if (status === 'expired') {
      alerts.push({ type: 'medicine_expired', severity: 'urgent', homeMedicineId: m.id, medicineName: m.name });
    } else if (status === 'soon') {
      alerts.push({ type: 'medicine_expiring', severity: 'warning', homeMedicineId: m.id, medicineName: m.name, daysLeft });
    }
  }

  const [watches] = await pool.query(
    `SELECT m.id, m.name FROM medicine_watches w JOIN medicines m ON m.id = w.medicine_id WHERE w.user_id = ?`,
    [userId],
  );
  const stock = await stockFor(watches.map((w) => w.id));
  for (const w of watches) {
    const s = stock.get(w.id);
    if (s) {
      alerts.push({
        type: 'medicine_available',
        severity: 'info',
        medicineId: w.id,
        medicineName: w.name,
        availableOffers: s.offers,
        lowestPrice: s.lowestPrice,
      });
    }
  }
}

// Vaccination alerts: one per child, for overdue doses or for the next dose that is due.
async function addVaccineAlerts(userId, today, alerts) {
  const [children] = await pool.query(
    `SELECT id, name, DATE_FORMAT(birth_date, '%Y-%m-%d') AS birthDate
       FROM children WHERE user_id = ? ORDER BY birth_date DESC, id`,
    [userId],
  );
  if (!children.length) return;
  const [rows] = await pool.query(
    `SELECT child_id AS childId, dose_code AS code, DATE_FORMAT(given_on, '%Y-%m-%d') AS givenOn
       FROM child_vaccinations WHERE child_id IN (?)`,
    [children.map((c) => c.id)],
  );
  for (const child of children) {
    const given = new Map(rows.filter((r) => r.childId === child.id).map((r) => [r.code, r]));
    const doses = vaccines.buildDoses({ birthDate: child.birthDate, given, today });
    const base = { childId: child.id, childName: child.name };
    const overdue = doses.filter((d) => d.status === 'overdue');
    if (overdue.length) {
      alerts.push({
        ...base,
        type: 'vaccine_overdue',
        severity: 'warning',
        overdueCount: overdue.length,
        vaccine: overdue[0].vaccine,
        dose: overdue[0].dose,
      });
      continue;
    }
    const due = doses.find((d) => d.status === 'due');
    if (due) {
      alerts.push({
        ...base,
        type: 'vaccine_due',
        severity: 'info',
        vaccine: due.vaccine,
        dose: due.dose,
        dueDate: due.dueDate,
        daysLeft: daysBetween(today, due.dueDate),
      });
    }
  }
}

// GET /api/alerts
// Things the logged-in patient should act on. The app turns the `type` into a message.
//   out_of_supply  no doses left            (urgent)
//   low_supply     only a few days left     (warning)  daysLeft
//   missed_dose    a dose from earlier today that was not marked (warning)  time
//   course_ending  the course ends soon     (info)     daysLeft
//   medicine_expired    a medicine in the home box has expired     (urgent)  homeMedicineId
//   medicine_expiring   one expires within 30 days                 (warning) homeMedicineId, daysLeft
//   medicine_available  a medicine the person asked to be told about is in stock now
//                                                                  (info)    medicineId, availableOffers, lowestPrice
//   vaccine_overdue     a child has doses past their grace period  (warning) childId, childName,
//                                                                  overdueCount, vaccine, dose
//   vaccine_due         a child's next dose is due within 14 days  (info)    childId, childName,
//                                                                  vaccine, dose, dueDate, daysLeft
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
    const alerts = [];
    await addHomeAndWatchAlerts(req.user.id, now.date, alerts);
    await addVaccineAlerts(req.user.id, now.date, alerts);
    if (!schedules.length) {
      alerts.sort((a, b) => SEVERITY_ORDER[a.severity] - SEVERITY_ORDER[b.severity]);
      return res.json(alerts);
    }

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
