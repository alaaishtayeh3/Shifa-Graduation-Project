// Erasing an account, used both by the person themselves and by a platform administrator.
//
// Personal and health details are deleted and the account can no longer sign in. Orders,
// prescriptions, donations, ratings and complaints stay (the account shows as "deleted"),
// because pharmacies and administrators need those records.
const crypto = require('crypto');
const bcrypt = require('bcryptjs');

// Rows that belong only to the person. Children take their vaccination records with them,
// schedules their dose times and logs, forum posts their comments and likes.
const PERSONAL_TABLES = [
  'user_addresses',
  'user_identities',
  'user_notification_preferences',
  'medication_schedules',
  'children',
  'home_medicines',
  'health_readings',
  'medicine_watches',
  'reward_points',
  'password_reset_requests',
  'forum_likes',
  'forum_reports',
  'forum_comments',
  'forum_posts',
];

// Orders still being handled block the deletion: the pharmacy has to finish or cancel them.
async function openOrders(conn, userId) {
  const [[open]] = await conn.query(
    `SELECT COUNT(*) AS count FROM orders
      WHERE user_id = ? AND status NOT IN ('completed', 'rejected', 'cancelled')`,
    [userId],
  );
  return open.count;
}

// Must run inside a transaction, with the user row already locked.
async function eraseAccount(conn, userId) {
  await conn.query('UPDATE pharmacies SET admin_user_id = NULL WHERE admin_user_id = ?', [userId]);
  // Reports about this person's comments would point at nothing once the comments go.
  await conn.query(
    `DELETE r FROM forum_reports r JOIN forum_comments c ON r.target_type = 'comment' AND c.id = r.target_id
      WHERE c.user_id = ?`,
    [userId],
  );
  await conn.query(
    `DELETE r FROM forum_reports r JOIN forum_posts p ON r.target_type = 'post' AND p.id = r.target_id
      WHERE p.user_id = ?`,
    [userId],
  );
  for (const table of PERSONAL_TABLES) {
    await conn.query(`DELETE FROM ${table} WHERE user_id = ?`, [userId]);
  }
  const unusable = await bcrypt.hash(crypto.randomBytes(32).toString('hex'), 10);
  await conn.query(
    `UPDATE users SET name = 'حساب محذوف', email = ?, password_hash = ?, role = 'patient',
            phone = NULL, date_of_birth = NULL, avatar_url = NULL, deleted_at = NOW()
      WHERE id = ?`,
    [`deleted-${userId}@deleted.invalid`, unusable, userId],
  );
}

module.exports = { PERSONAL_TABLES, openOrders, eraseAccount };
