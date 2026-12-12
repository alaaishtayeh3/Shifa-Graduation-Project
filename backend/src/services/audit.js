const pool = require('../config/db');

// Notes an administrator's action. Pass the transaction's connection as `db` so the
// entry is saved only if the action is.
async function record(req, { category, action, target, deletion = false }, db = pool) {
  await db.query(
    `INSERT INTO audit_log (actor_id, actor_name, category, action, target, is_deletion)
     SELECT id, name, ?, ?, ?, ? FROM users WHERE id = ?`,
    [category, action, String(target).slice(0, 255), deletion, req.user.id],
  );
}

module.exports = { record };
