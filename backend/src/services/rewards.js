const pool = require('../config/db');

// Points a patient earns. Change the numbers here to change the rules.
const RULES = {
  order_completed: 10,
  donation_accepted: 50,
};

// Gives points for an event. The same event (reason + id) is only ever rewarded once, so
// calling this again is harmless. `db` is a pool or a connection (to join a transaction).
async function awardPoints(userId, reason, refId, db = pool) {
  await db.query(
    'INSERT IGNORE INTO reward_points (user_id, points, reason, ref_id) VALUES (?, ?, ?, ?)',
    [userId, RULES[reason], reason, refId],
  );
}

module.exports = { RULES, awardPoints };
