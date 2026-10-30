const { Router } = require('express');

const pool = require('../config/db');
const { palestineNow, addDays, daysBetween } = require('../services/time');

// Mounted under /api/pharmacy-admin/alerts, after the middleware that
// authenticates the admin and sets req.pharmacy.
const router = Router();

const SEVERITY_ORDER = { urgent: 0, warning: 1 };

// GET /api/pharmacy-admin/alerts?days=30
// Stock and expiry problems plus the work waiting for the pharmacy. `days` is how far
// ahead to warn about expiry (default 30).
//   expired        past its expiry date                 (urgent)
//   out_of_stock   quantity is 0                        (urgent)
//   expiring_soon  expires within `days`                (warning)  daysLeft
//   low_stock      quantity at or below the threshold   (warning)
router.get('/', async (req, res, next) => {
  try {
    const days = req.query.days === undefined ? 30 : Number(req.query.days);
    if (!Number.isInteger(days) || days < 0 || days > 365) {
      return res.status(400).json({ error: 'days must be a whole number from 0 to 365' });
    }
    const today = palestineNow().date;
    const horizon = addDays(today, days);

    const [rows] = await pool.query(
      `SELECT m.id AS medicineId, m.name, pm.quantity, pm.low_stock_threshold AS lowStockThreshold,
              DATE_FORMAT(pm.expiry_date, '%Y-%m-%d') AS expiryDate
         FROM pharmacy_medicines pm JOIN medicines m ON m.id = pm.medicine_id
        WHERE pm.pharmacy_id = ?
          AND (pm.quantity IS NOT NULL OR pm.expiry_date IS NOT NULL)`,
      [req.pharmacy.id],
    );

    const alerts = [];
    for (const r of rows) {
      const base = {
        medicineId: r.medicineId,
        name: r.name,
        quantity: r.quantity,
        lowStockThreshold: r.lowStockThreshold,
        expiryDate: r.expiryDate,
      };
      if (r.expiryDate && r.expiryDate < today) {
        alerts.push({ ...base, type: 'expired', severity: 'urgent', daysLeft: daysBetween(today, r.expiryDate) });
      } else if (r.expiryDate && r.expiryDate <= horizon) {
        alerts.push({ ...base, type: 'expiring_soon', severity: 'warning', daysLeft: daysBetween(today, r.expiryDate) });
      }
      if (r.quantity === 0) {
        alerts.push({ ...base, type: 'out_of_stock', severity: 'urgent' });
      } else if (r.quantity !== null && r.quantity <= r.lowStockThreshold) {
        alerts.push({ ...base, type: 'low_stock', severity: 'warning' });
      }
    }
    alerts.sort(
      (a, b) => SEVERITY_ORDER[a.severity] - SEVERITY_ORDER[b.severity] || a.name.localeCompare(b.name),
    );

    const [[work]] = await pool.query(
      `SELECT (SELECT COUNT(*) FROM orders WHERE pharmacy_id = ? AND status = 'pending') AS pendingOrders,
              (SELECT COUNT(*) FROM prescriptions pr JOIN orders o ON o.id = pr.order_id
                WHERE o.pharmacy_id = ? AND pr.status = 'pending') AS prescriptionsToReview`,
      [req.pharmacy.id, req.pharmacy.id],
    );
    res.json({ summary: work, alerts });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
