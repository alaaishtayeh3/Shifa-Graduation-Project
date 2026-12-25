const jwt = require('jsonwebtoken');

const pool = require('../config/db');

// Checks the login token, then reads the user's role from the database instead of trusting
// the one inside the token. That way a role change (a new pharmacy admin, a removed admin)
// or a deleted account takes effect on the next request, not when the old token expires.
async function requireAuth(req, res, next) {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : null;
  if (!token) return res.status(401).json({ error: 'Missing token' });

  let payload;
  try {
    payload = jwt.verify(token, process.env.JWT_SECRET);
  } catch (err) {
    return res.status(401).json({ error: 'Invalid or expired token' });
  }

  try {
    const [rows] = await pool.query(
      `SELECT id, role, suspended_at AS suspendedAt, deleted_at AS deletedAt,
              token_version AS tokenVersion
         FROM users WHERE id = ?`,
      [payload.id],
    );
    if (!rows.length || rows[0].deletedAt) {
      return res.status(401).json({ error: 'This account no longer exists' });
    }
    if (rows[0].suspendedAt) return res.status(401).json({ error: 'This account is suspended' });
    if (Number(payload.v || 0) !== Number(rows[0].tokenVersion || 0)) {
      return res.status(401).json({ error: 'Signed out on all devices. Please sign in again.' });
    }
    req.user = { id: rows[0].id, role: rows[0].role };
    next();
  } catch (err) {
    next(err);
  }
}

function requireRole(...roles) {
  return (req, res, next) => {
    if (!req.user || !roles.includes(req.user.role)) {
      return res.status(403).json({ error: 'Forbidden' });
    }
    next();
  };
}

// Like requireAuth, but a visitor without a (valid) token just carries on as nobody.
// For pages that anyone can read and that show a little more to a signed-in user.
async function optionalAuth(req, res, next) {
  if (!(req.headers.authorization || '').startsWith('Bearer ')) return next();
  return requireAuth(req, {
    status: () => ({ json: () => next() }),
  }, next);
}

module.exports = { requireAuth, requireRole, optionalAuth };
