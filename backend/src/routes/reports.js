const { Router } = require('express');

const reports = require('../services/reports');

// Reports for one pharmacy ('pharmacy', needs req.pharmacy) or for the whole platform
// ('platform'). Both are mounted behind an admin check by the caller.
//
// Every endpoint takes ?from=2026-01-01&to=2026-01-31 (default: the last 30 days, at most 366 days).
// The ones that return a list also take ?format=csv to download a spreadsheet file.
// Orders are counted on the day they were placed, in the database's time zone.
function reportsRouter(scope) {
  const router = Router();
  const pharmacyIdOf = (req) => (scope === 'pharmacy' ? req.pharmacy.id : null);

  // Reads the date range, answering 400 when it is wrong.
  function rangeOf(req, res) {
    const range = reports.parseRange(req.query);
    if (range.error) res.status(400).json({ error: range.error });
    return range.error ? null : range;
  }

  function limitOf(req, res) {
    const limit = req.query.limit === undefined ? 10 : Number(req.query.limit);
    if (!Number.isInteger(limit) || limit < 1 || limit > 100) {
      res.status(400).json({ error: 'limit must be a whole number from 1 to 100' });
      return null;
    }
    return limit;
  }

  // JSON by default, a CSV download with ?format=csv.
  function send(req, res, name, rows, columns) {
    const { format } = req.query;
    if (format === undefined || format === 'json') return res.json(rows);
    if (format !== 'csv') return res.status(400).json({ error: "format must be 'json' or 'csv'" });
    res.type('text/csv; charset=utf-8');
    res.attachment(`${name}.csv`);
    return res.send(reports.toCsv(rows, columns));
  }

  // GET .../summary  -> orders by status, revenue, average order, ratings, prescriptions
  // (platform scope also returns users, pharmacies and donations)
  router.get('/summary', async (req, res, next) => {
    try {
      const range = rangeOf(req, res);
      if (!range) return;
      const result = await reports.summary(range, pharmacyIdOf(req));
      if (scope === 'platform') result.platform = await reports.platformOverview(range);
      res.json(result);
    } catch (err) {
      next(err);
    }
  });

  // GET .../sales-by-day
  router.get('/sales-by-day', async (req, res, next) => {
    try {
      const range = rangeOf(req, res);
      if (!range) return;
      const days = await reports.salesByDay(range, pharmacyIdOf(req));
      send(req, res, `sales-${range.from}-to-${range.to}`, days, ['date', 'orders', 'completed', 'revenue']);
    } catch (err) {
      next(err);
    }
  });

  // GET .../top-medicines?limit=10
  router.get('/top-medicines', async (req, res, next) => {
    try {
      const range = rangeOf(req, res);
      const limit = range && limitOf(req, res);
      if (!range || !limit) return;
      const rows = await reports.topMedicines(range, pharmacyIdOf(req), limit);
      send(req, res, `top-medicines-${range.from}-to-${range.to}`, rows, [
        'medicineId', 'name', 'strength', 'units', 'revenue', 'orders',
      ]);
    } catch (err) {
      next(err);
    }
  });

  if (scope === 'platform') {
    // GET /api/platform-admin/reports/top-pharmacies?limit=10
    router.get('/top-pharmacies', async (req, res, next) => {
      try {
        const range = rangeOf(req, res);
        const limit = range && limitOf(req, res);
        if (!range || !limit) return;
        const rows = await reports.topPharmacies(range, limit);
        send(req, res, `top-pharmacies-${range.from}-to-${range.to}`, rows, [
          'pharmacyId', 'name', 'area', 'completedOrders', 'revenue', 'averageRating', 'ratingCount',
        ]);
      } catch (err) {
        next(err);
      }
    });
  }

  return router;
}

module.exports = reportsRouter;
