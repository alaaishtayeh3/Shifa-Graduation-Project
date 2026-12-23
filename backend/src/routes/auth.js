const { Router } = require('express');
const crypto = require('crypto');
const bcrypt = require('bcryptjs');

const pool = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const rateLimit = require('../middleware/rateLimit');
const socialAuth = require('../services/socialAuth');

const router = Router();

// Slows down password guessing: attempts are limited per device (IP address) and, for login,
// also per email address, so one account cannot be attacked from many addresses.
const WINDOW_MS = 15 * 60 * 1000;
const perDevice = rateLimit({
  windowMs: WINDOW_MS,
  max: Number(process.env.AUTH_RATE_LIMIT_MAX) || 20,
  message: 'Too many attempts from this device, please try again in a few minutes',
});
const perEmail = rateLimit({
  windowMs: WINDOW_MS,
  max: Number(process.env.AUTH_EMAIL_RATE_LIMIT_MAX) || 10,
  key: (req) => {
    const email = req.body && req.body.email;
    return typeof email === 'string' && email ? `email:${email.toLowerCase()}` : null;
  },
  message: 'Too many attempts for this account, please try again in a few minutes',
});

// Compared against when the email is unknown, so a missing account takes as long to reject
// as a wrong password and the response time does not reveal which emails exist.
const DUMMY_HASH = bcrypt.hashSync('not-a-real-password', 10);

const { signToken } = require('../services/tokens');

function publicUser(u) {
  return { id: u.id, name: u.name, email: u.email, role: u.role };
}

// POST /api/auth/register  { name, email, password }
// Public sign-up always creates a patient; admin roles are assigned separately.
router.post('/register', perDevice, async (req, res, next) => {
  try {
    const { name, email, password } = req.body || {};
    if (!name || !email || !password || password.length < 8) {
      return res
        .status(400)
        .json({ error: 'name, email and a password of at least 8 characters are required' });
    }

    const [existing] = await pool.query('SELECT id FROM users WHERE email = ?', [email]);
    if (existing.length) return res.status(409).json({ error: 'Email already registered' });

    const hash = await bcrypt.hash(password, 10);
    const [r] = await pool.query(
      'INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, ?)',
      [name, email, hash, 'patient'],
    );
    const user = { id: r.insertId, name, email, role: 'patient' };
    res.status(201).json({ token: signToken(user), user });
  } catch (err) {
    next(err);
  }
});

// POST /api/auth/login  { email, password }
router.post('/login', perDevice, perEmail, async (req, res, next) => {
  try {
    const { email, password } = req.body || {};
    if (!email || !password) {
      return res.status(400).json({ error: 'email and password are required' });
    }

    const [rows] = await pool.query('SELECT * FROM users WHERE email = ?', [email]);
    const user = rows[0];
    const passwordOk = await bcrypt.compare(password, user ? user.password_hash : DUMMY_HASH);
    if (!user || !passwordOk || user.deleted_at) {
      return res.status(401).json({ error: 'Invalid email or password' });
    }
    // Said only to someone who knows the password, so it reveals nothing to others.
    if (user.suspended_at) return res.status(403).json({ error: 'This account is suspended' });
    res.json({ token: signToken(user), user: publicUser(user) });
  } catch (err) {
    next(err);
  }
});

// GET /api/auth/providers
// Which social sign-in buttons work on this server (the ids are public, safe to expose).
router.get('/providers', (req, res) => res.json(socialAuth.providers()));

// POST /api/auth/password-reset-requests  { email, contact? }
// Sends "I forgot my password" to the platform administrators. The answer is the same
// whether or not the email has an account, so it cannot be used to find out who is registered.
const resetRequests = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: Number(process.env.RESET_REQUEST_RATE_LIMIT_MAX) || 5,
  message: 'Too many requests from this device, please try again later',
});
router.post('/password-reset-requests', resetRequests, perEmail, async (req, res, next) => {
  try {
    const email = typeof req.body?.email === 'string' ? req.body.email.trim().toLowerCase() : '';
    const contact = typeof req.body?.contact === 'string' ? req.body.contact.trim().slice(0, 120) : '';
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 190) {
      return res.status(400).json({ error: 'A valid email is required' });
    }
    const [[user]] = await pool.query(
      'SELECT id FROM users WHERE email = ? AND deleted_at IS NULL',
      [email],
    );
    if (user) {
      const [open] = await pool.query(
        'UPDATE password_reset_requests SET contact = COALESCE(?, contact), created_at = NOW() WHERE user_id = ? AND handled_at IS NULL',
        [contact || null, user.id],
      );
      if (!open.affectedRows) {
        await pool.query(
          'INSERT INTO password_reset_requests (user_id, contact) VALUES (?, ?)',
          [user.id, contact || null],
        );
      }
    }
    res.status(202).json({ received: true });
  } catch (err) {
    next(err);
  }
});

// Finds the user for a verified Google/Facebook account, linking or creating one if needed.
async function userForIdentity(provider, identity) {
  const { providerUserId, email, name } = identity;
  const findLinked = async () => {
    const [rows] = await pool.query(
      `SELECT u.* FROM user_identities i JOIN users u ON u.id = i.user_id
        WHERE i.provider = ? AND i.provider_user_id = ?`,
      [provider, providerUserId],
    );
    return rows[0];
  };

  const linked = await findLinked();
  if (linked) return linked;

  // IGNORE: a simultaneous sign-in of the same person may have added this row already.
  const link = (userId) =>
    pool.query(
      'INSERT IGNORE INTO user_identities (user_id, provider, provider_user_id) VALUES (?, ?, ?)',
      [userId, provider, providerUserId],
    );

  const [byEmail] = await pool.query('SELECT * FROM users WHERE email = ?', [email]);
  if (byEmail.length) {
    // Never attach a social login to an admin account: it would be a way around the password.
    if (byEmail[0].role !== 'patient') {
      const err = new Error('This email belongs to a staff account. Please sign in with your password.');
      err.status = 403;
      throw err;
    }
    await link(byEmail[0].id);
    return byEmail[0];
  }

  // Social users never type a password, so store a random one nobody can guess or use.
  const hash = await bcrypt.hash(crypto.randomBytes(32).toString('hex'), 10);
  try {
    const [r] = await pool.query(
      'INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, ?)',
      [name.slice(0, 120), email, hash, 'patient'],
    );
    await link(r.insertId);
    return { id: r.insertId, name: name.slice(0, 120), email, role: 'patient' };
  } catch (err) {
    // Two sign-ins for the same new person at once: the other one created the account first,
    // so use it (it may not have linked the identity yet, which is done here too).
    if (err.code !== 'ER_DUP_ENTRY') throw err;
    const [winner] = await pool.query('SELECT * FROM users WHERE email = ?', [email]);
    if (!winner.length) throw err;
    await link(winner[0].id);
    return winner[0];
  }
}

function socialLogin(provider, verify, field) {
  return async (req, res, next) => {
    try {
      const proof = req.body && req.body[field];
      if (!proof || typeof proof !== 'string') {
        return res.status(400).json({ error: `${field} is required` });
      }
      const identity = await verify(proof);
      const user = await userForIdentity(provider, identity);
      if (user.suspended_at) return res.status(403).json({ error: 'This account is suspended' });
      res.json({ token: signToken(user), user: publicUser(user) });
    } catch (err) {
      if (err.status) return res.status(err.status).json({ error: err.message });
      next(err);
    }
  };
}

// POST /api/auth/google  { idToken }      -> { token, user }, same as login
router.post('/google', perDevice, socialLogin('google', socialAuth.verifyGoogleIdToken, 'idToken'));

// POST /api/auth/facebook  { accessToken } -> { token, user }, same as login
router.post(
  '/facebook',
  perDevice,
  socialLogin('facebook', socialAuth.verifyFacebookToken, 'accessToken'),
);

// GET /api/auth/me
router.get('/me', requireAuth, async (req, res, next) => {
  try {
    const [rows] = await pool.query('SELECT id, name, email, role FROM users WHERE id = ?', [
      req.user.id,
    ]);
    if (!rows.length) return res.status(404).json({ error: 'User not found' });
    res.json(rows[0]);
  } catch (err) {
    next(err);
  }
});

module.exports = router;
