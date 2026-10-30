const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const { RULES } = require('../services/rewards');

const router = Router();

// GET /api/rewards  (any logged-in user)
// { balance, rules: [{reason, points}], history: [{id, points, reason, refId, createdAt}] }
// Points come from completed orders and accepted donations; there is nothing to redeem yet.
router.get('/', requireAuth, async (req, res, next) => {
  try {
    const [[sum]] = await pool.query(
      'SELECT COALESCE(SUM(points), 0) AS balance FROM reward_points WHERE user_id = ?',
      [req.user.id],
    );
    const [history] = await pool.query(
      `SELECT id, points, reason, ref_id AS refId, created_at AS createdAt
         FROM reward_points WHERE user_id = ? ORDER BY id DESC LIMIT 100`,
      [req.user.id],
    );
    res.json({
      balance: Number(sum.balance),
      rules: Object.entries(RULES).map(([reason, points]) => ({ reason, points })),
      history,
    });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
