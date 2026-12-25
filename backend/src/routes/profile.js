const { Router } = require('express');
const bcrypt = require('bcryptjs');

const pool = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const rateLimit = require('../middleware/rateLimit');
const { record } = require('../services/audit');
const { handle, transaction } = require('../services/http');
const { openOrders, eraseAccount } = require('../services/accountDeletion');
const { signToken } = require('../services/tokens');

const router = Router();
const PASSWORD_HASH_ROUNDS = 10;
const MIN_PASSWORD_LENGTH = 8;
const MAX_BCRYPT_PASSWORD_BYTES = 72;
const ALLOWED_FIELDS = new Set(['name', 'phone', 'dateOfBirth', 'avatarUrl']);
const ADDRESS_FIELDS = new Set([
  'label',
  'city',
  'area',
  'neighborhood',
  'street',
  'buildingDetails',
  'deliveryInstructions',
  'latitude',
  'longitude',
  'isDefault',
]);
const ADDRESS_LABELS = new Set(['home', 'work', 'other']);
const ADDRESS_TEXT_FIELDS = {
  city: { column: 'city', max: 120, required: true },
  area: { column: 'area', max: 120, required: true },
  neighborhood: { column: 'neighborhood', max: 120, required: true },
  street: { column: 'street', max: 180, required: true },
  buildingDetails: { column: 'building_details', max: 500, required: false },
  deliveryInstructions: {
    column: 'delivery_instructions',
    max: 500,
    required: false,
  },
};
const NOTIFICATION_PREFERENCE_FIELDS = {
  order_updates: 'order_updates',
  medication_reminders: 'medication_reminders',
  medicine_availability: 'medicine_availability',
  promotions: 'promotions',
};
const NOTIFICATION_PREFERENCE_DEFAULTS = {
  order_updates: true,
  medication_reminders: true,
  medicine_availability: false,
  promotions: false,
};

function validationError(message) {
  const err = new Error(message);
  err.status = 400;
  return err;
}

router.post('/change-password', requireAuth, async (req, res, next) => {
  try {
    const body = req.body;
    if (!body || typeof body !== 'object' || Array.isArray(body)) {
      return res.status(400).json({ error: 'A JSON object is required' });
    }
    const fields = Object.keys(body);
    if (fields.some((field) => !['currentPassword', 'newPassword'].includes(field))) {
      return res.status(400).json({ error: 'Only currentPassword and newPassword are supported' });
    }
    const { currentPassword, newPassword } = body;
    if (typeof currentPassword !== 'string' || !currentPassword || typeof newPassword !== 'string') {
      return res.status(400).json({ error: 'currentPassword and newPassword are required' });
    }
    if (newPassword.length < MIN_PASSWORD_LENGTH) {
      return res.status(400).json({ error: `newPassword must be at least ${MIN_PASSWORD_LENGTH} characters` });
    }
    if (Buffer.byteLength(newPassword, 'utf8') > MAX_BCRYPT_PASSWORD_BYTES) {
      return res.status(400).json({ error: `newPassword must be at most ${MAX_BCRYPT_PASSWORD_BYTES} UTF-8 bytes` });
    }

    const [users] = await pool.query('SELECT password_hash FROM users WHERE id = ?', [req.user.id]);
    if (!users.length) return res.status(404).json({ error: 'User not found' });
    const currentHash = users[0].password_hash;
    if (!(await bcrypt.compare(currentPassword, currentHash))) {
      return res.status(401).json({ error: 'Current password is incorrect or no local password is configured' });
    }
    if (await bcrypt.compare(newPassword, currentHash)) {
      return res.status(400).json({ error: 'newPassword must differ from currentPassword' });
    }

    const newHash = await bcrypt.hash(newPassword, PASSWORD_HASH_ROUNDS);
    const [update] = await pool.query(
      'UPDATE users SET password_hash = ? WHERE id = ? AND password_hash = ?',
      [newHash, req.user.id, currentHash],
    );
    if (!update.affectedRows) {
      return res.status(409).json({ error: 'Password changed during this request; please try again' });
    }
    res.json({ message: 'Password changed successfully' });
  } catch (err) {
    next(err);
  }
});

function readNullableString(value, field, maxLength) {
  if (value === null) return null;
  if (typeof value !== 'string') {
    throw validationError(`${field} must be a string or null`);
  }
  const normalized = value.trim();
  if (!normalized) return null;
  if (normalized.length > maxLength) {
    throw validationError(`${field} must be at most ${maxLength} characters`);
  }
  return normalized;
}

function validateName(value) {
  if (typeof value !== 'string') {
    throw validationError('name must be a string');
  }
  const name = value.trim();
  if (!name || name.length > 120 || /[\u0000-\u001f\u007f]/.test(name)) {
    throw validationError('name must contain 1 to 120 valid characters');
  }
  return name;
}

function validatePhone(value) {
  const phone = readNullableString(value, 'phone', 30);
  if (phone === null) return null;
  if (!/^\+?[0-9][0-9\s().-]*$/.test(phone)) {
    throw validationError('phone must be a valid international phone number');
  }
  const digits = phone.replace(/\D/g, '');
  if (digits.length < 7 || digits.length > 15) {
    throw validationError('phone must contain 7 to 15 digits');
  }
  return phone;
}

function validateDateOfBirth(value) {
  if (value === null || value === '') return null;
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    throw validationError('dateOfBirth must use YYYY-MM-DD format or be null');
  }
  const date = new Date(`${value}T00:00:00.000Z`);
  if (
    Number.isNaN(date.getTime()) ||
    date.toISOString().slice(0, 10) !== value ||
    value < '1000-01-01' ||
    value > new Date().toISOString().slice(0, 10)
  ) {
    throw validationError('dateOfBirth must be a real date that is not in the future');
  }
  return value;
}

function validateAvatarUrl(value) {
  const avatarUrl = readNullableString(value, 'avatarUrl', 2048);
  if (avatarUrl === null) return null;
  let parsed;
  try {
    parsed = new URL(avatarUrl);
  } catch (_) {
    throw validationError('avatarUrl must be a valid HTTPS URL or null');
  }
  if (parsed.protocol !== 'https:' || !parsed.hostname || parsed.username || parsed.password) {
    throw validationError('avatarUrl must be a valid HTTPS URL or null');
  }
  return parsed.toString();
}

function addressRequestBody(body, { partial = false } = {}) {
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw validationError('A JSON object is required');
  }
  const fields = Object.keys(body);
  const unknown = fields.filter((field) => !ADDRESS_FIELDS.has(field));
  if (unknown.length) {
    throw validationError(`Unsupported address field: ${unknown.join(', ')}`);
  }
  if (!fields.length) throw validationError('At least one address field is required');

  const address = {};
  if (fields.includes('label')) {
    if (!ADDRESS_LABELS.has(body.label)) {
      throw validationError('label must be home, work, or other');
    }
    address.label = body.label;
  } else if (!partial) {
    throw validationError('label is required');
  }

  for (const [field, definition] of Object.entries(ADDRESS_TEXT_FIELDS)) {
    if (!fields.includes(field)) {
      if (definition.required && !partial) {
        throw validationError(`${field} is required`);
      }
      continue;
    }

    const value = body[field];
    if (value === null && definition.required) {
      throw validationError(`${field} is required`);
    }
    const normalized = readNullableString(value, field, definition.max);
    if (definition.required && normalized === null) {
      throw validationError(`${field} is required`);
    }
    address[definition.column] = normalized;
  }

  for (const field of ['latitude', 'longitude']) {
    if (!fields.includes(field)) continue;
    const value = body[field];
    if (value === null || value === '') {
      address[field] = null;
      continue;
    }
    if (typeof value !== 'number' || !Number.isFinite(value)) {
      throw validationError(`${field} must be a finite number or null`);
    }
    const min = field === 'latitude' ? -90 : -180;
    const max = field === 'latitude' ? 90 : 180;
    if (value < min || value > max) {
      throw validationError(`${field} must be between ${min} and ${max}`);
    }
    address[field] = value;
  }

  if (fields.includes('isDefault')) {
    if (typeof body.isDefault !== 'boolean') {
      throw validationError('isDefault must be a boolean');
    }
    address.is_default = body.isDefault;
  }

  return address;
}

function ensureCoordinatePair(latitude, longitude) {
  if ((latitude == null) !== (longitude == null)) {
    throw validationError('latitude and longitude must be provided or cleared together');
  }
}

async function withAddressTransaction(userId, action) {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const [users] = await conn.query('SELECT id FROM users WHERE id = ? FOR UPDATE', [userId]);
    if (!users.length) {
      await conn.rollback();
      return { notFound: true };
    }
    const value = await action(conn);
    await conn.commit();
    return { notFound: false, value };
  } catch (err) {
    await conn.rollback().catch(() => {});
    throw err;
  } finally {
    conn.release();
  }
}

async function selectAddress(conn, userId, addressId, lock = false) {
  const [rows] = await conn.query(
    `SELECT id, label, city, area, neighborhood, street,
            building_details AS buildingDetails,
            delivery_instructions AS deliveryInstructions,
            CAST(latitude AS DOUBLE) AS latitude,
            CAST(longitude AS DOUBLE) AS longitude,
            is_default AS isDefault, created_at AS createdAt, updated_at AS updatedAt
       FROM user_addresses WHERE id = ? AND user_id = ?${lock ? ' FOR UPDATE' : ''}`,
    [addressId, userId],
  );
  if (!rows.length) return null;
  return { ...rows[0], isDefault: Boolean(rows[0].isDefault) };
}

async function listAddresses(userId) {
  const [rows] = await pool.query(
    `SELECT id, label, city, area, neighborhood, street,
            building_details AS buildingDetails,
            delivery_instructions AS deliveryInstructions,
            CAST(latitude AS DOUBLE) AS latitude,
            CAST(longitude AS DOUBLE) AS longitude,
            is_default AS isDefault, created_at AS createdAt, updated_at AS updatedAt
       FROM user_addresses WHERE user_id = ?
       ORDER BY is_default DESC, created_at DESC, id DESC`,
    [userId],
  );
  return rows.map((address) => ({
    ...address,
    isDefault: Boolean(address.isDefault),
  }));
}

function parseAddressId(value) {
  if (!/^[1-9]\d*$/.test(value || '')) {
    throw validationError('addressId must be a positive integer');
  }
  const id = Number(value);
  if (!Number.isSafeInteger(id) || id > 2147483647) {
    throw validationError('addressId must be a positive integer');
  }
  return id;
}

function addressError(err, res, next) {
  if (err.status === 400) return res.status(400).json({ error: err.message });
  if (err.code === 'ER_DUP_ENTRY') {
    return res.status(409).json({ error: 'This user already has a default address' });
  }
  next(err);
}

async function getProfile(userId) {
  const [rows] = await pool.query(
    `SELECT id, name, email, role, phone,
            DATE_FORMAT(date_of_birth, '%Y-%m-%d') AS dateOfBirth,
            avatar_url AS avatarUrl
       FROM users WHERE id = ?`,
    [userId],
  );
  return rows[0] || null;
}

async function ensureNotificationPreferences(userId) {
  await pool.query(
    `INSERT IGNORE INTO user_notification_preferences (user_id) VALUES (?)`,
    [userId],
  );
  const [rows] = await pool.query(
    `SELECT order_updates AS order_updates,
            medication_reminders AS medication_reminders,
            medicine_availability AS medicine_availability,
            promotions AS promotions
       FROM user_notification_preferences WHERE user_id = ?`,
    [userId],
  );
  if (!rows.length) return null;
  return Object.fromEntries(
    Object.keys(NOTIFICATION_PREFERENCE_DEFAULTS).map((field) => [field, Boolean(rows[0][field])]),
  );
}

router.get('/notification-preferences', requireAuth, async (req, res, next) => {
  try {
    const preferences = await ensureNotificationPreferences(req.user.id);
    if (!preferences) return res.status(404).json({ error: 'User not found' });
    res.json(preferences);
  } catch (err) {
    next(err);
  }
});

router.patch('/notification-preferences', requireAuth, async (req, res, next) => {
  try {
    const body = req.body;
    if (!body || typeof body !== 'object' || Array.isArray(body)) {
      return res.status(400).json({ error: 'A JSON object is required' });
    }
    const fields = Object.keys(body);
    const unknown = fields.filter((field) => !Object.hasOwn(NOTIFICATION_PREFERENCE_FIELDS, field));
    if (unknown.length) {
      return res.status(400).json({ error: `Unsupported notification preference: ${unknown.join(', ')}` });
    }
    if (!fields.length) {
      return res.status(400).json({ error: 'At least one notification preference is required' });
    }
    for (const field of fields) {
      if (typeof body[field] !== 'boolean') {
        return res.status(400).json({ error: `${field} must be a boolean` });
      }
    }

    const columns = fields.map((field) => NOTIFICATION_PREFERENCE_FIELDS[field]);
    const insertColumns = ['user_id', ...columns];
    const insertValues = [req.user.id, ...columns.map((column) => body[column])];
    const updates = columns.map((column) => `\`${column}\` = VALUES(\`${column}\`)`).join(', ');
    await pool.query(
      `INSERT INTO user_notification_preferences (${insertColumns.map((column) => `\`${column}\``).join(', ')})
       VALUES (${insertColumns.map(() => '?').join(', ')})
       ON DUPLICATE KEY UPDATE ${updates}`,
      insertValues,
    );
    const preferences = await ensureNotificationPreferences(req.user.id);
    if (!preferences) return res.status(404).json({ error: 'User not found' });
    res.json(preferences);
  } catch (err) {
    next(err);
  }
});

// POST /api/profile/sign-out-everywhere
// Ends every session of the account and hands this device a fresh token, so it
// stays signed in while the others are sent back to the sign-in page.
router.post(
  '/sign-out-everywhere',
  requireAuth,
  rateLimit({ windowMs: 15 * 60 * 1000, max: 5 }),
  handle(async (req, res) => {
    await pool.query('UPDATE users SET token_version = token_version + 1 WHERE id = ?', [req.user.id]);
    const [[user]] = await pool.query('SELECT id, role, token_version FROM users WHERE id = ?', [req.user.id]);
    res.json({ token: signToken(user) });
  }),
);

// DELETE /api/profile  { confirm: "DELETE", password? }
// A patient deletes their own account. Someone with a password types it again; someone who
// only ever signed in with Google or Facebook has no password, so the confirmation is enough.
// Staff accounts are deleted by a platform administrator instead.
router.delete('/', requireAuth, rateLimit({ windowMs: 15 * 60 * 1000, max: 5 }), handle(async (req, res) => {
  const body = req.body && typeof req.body === 'object' && !Array.isArray(req.body) ? req.body : {};
  if (body.confirm !== 'DELETE') {
    return res.status(400).json({ error: 'Send confirm: "DELETE" to delete the account' });
  }
  const password = body.password;
  if (password !== undefined && (typeof password !== 'string' || !password)) {
    return res.status(400).json({ error: 'password must be a non-empty string' });
  }
  await transaction(pool, res, async (conn) => {
    const [[user]] = await conn.query(
      'SELECT id, email, role, password_hash FROM users WHERE id = ? AND deleted_at IS NULL FOR UPDATE',
      [req.user.id],
    );
    if (!user) return [404, { error: 'User not found' }];
    if (user.role !== 'patient') {
      return [403, { error: 'Staff accounts are deleted by a platform administrator' }];
    }
    if (password === undefined) {
      const [[linked]] = await conn.query(
        'SELECT COUNT(*) AS count FROM user_identities WHERE user_id = ?',
        [user.id],
      );
      if (!linked.count) return [400, { error: 'password is required' }];
    } else if (!(await bcrypt.compare(password, user.password_hash))) {
      return [401, { error: 'The password is incorrect' }];
    }
    if (await openOrders(conn, user.id)) {
      return [409, { error: 'You have orders in progress; wait for them to finish or cancel them first' }];
    }
    // Recorded first, while the account still has its name.
    await record(req, { category: 'accounts', action: 'self_deleted', target: user.email, deletion: true }, conn);
    await eraseAccount(conn, user.id);
    return [204];
  });
}));

// GET /api/profile: the authenticated user's public profile only.
router.get('/', requireAuth, async (req, res, next) => {
  try {
    const profile = await getProfile(req.user.id);
    if (!profile) return res.status(404).json({ error: 'User not found' });
    res.json(profile);
  } catch (err) {
    next(err);
  }
});

// PATCH /api/profile: only explicitly supported profile fields can be changed.
router.patch('/', requireAuth, async (req, res, next) => {
  try {
    const body = req.body;
    if (!body || typeof body !== 'object' || Array.isArray(body)) {
      return res.status(400).json({ error: 'A JSON object is required' });
    }

    const fields = Object.keys(body);
    const unknown = fields.filter((field) => !ALLOWED_FIELDS.has(field));
    if (unknown.length) {
      return res.status(400).json({
        error: `Unsupported profile field: ${unknown.join(', ')}`,
      });
    }
    if (!fields.length) {
      return res.status(400).json({ error: 'At least one profile field is required' });
    }

    const updates = {};
    for (const field of fields) {
      switch (field) {
        case 'name':
          updates.name = validateName(body.name);
          break;
        case 'phone':
          updates.phone = validatePhone(body.phone);
          break;
        case 'dateOfBirth':
          updates.date_of_birth = validateDateOfBirth(body.dateOfBirth);
          break;
        case 'avatarUrl':
          updates.avatar_url = validateAvatarUrl(body.avatarUrl);
          break;
      }
    }

    const columns = Object.keys(updates);
    const assignments = columns.map((column) => `\`${column}\` = ?`).join(', ');
    const values = columns.map((column) => updates[column]);
    await pool.query(
      `UPDATE users SET ${assignments} WHERE id = ?`,
      [...values, req.user.id],
    );

    const profile = await getProfile(req.user.id);
    if (!profile) return res.status(404).json({ error: 'User not found' });
    res.json(profile);
  } catch (err) {
    if (err.status === 400) return res.status(400).json({ error: err.message });
    next(err);
  }
});

// Address reads are always scoped to the authenticated account.
router.get('/addresses', requireAuth, async (req, res, next) => {
  try {
    res.json(await listAddresses(req.user.id));
  } catch (err) {
    next(err);
  }
});

router.post('/addresses', requireAuth, async (req, res, next) => {
  try {
    const address = addressRequestBody(req.body);
    address.latitude ??= null;
    address.longitude ??= null;
    ensureCoordinatePair(address.latitude, address.longitude);
    const isDefault = address.is_default ?? false;

    const result = await withAddressTransaction(req.user.id, async (conn) => {
      if (isDefault) {
        await conn.query(
          'UPDATE user_addresses SET is_default = FALSE WHERE user_id = ? AND is_default = TRUE',
          [req.user.id],
        );
      }
      const [insert] = await conn.query(
        `INSERT INTO user_addresses (
           user_id, label, city, area, neighborhood, street, building_details,
           delivery_instructions, latitude, longitude, is_default
         ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        [
          req.user.id,
          address.label,
          address.city,
          address.area,
          address.neighborhood,
          address.street,
          address.building_details ?? null,
          address.delivery_instructions ?? null,
          address.latitude,
          address.longitude,
          isDefault,
        ],
      );
      return selectAddress(conn, req.user.id, insert.insertId);
    });
    if (result.notFound) return res.status(404).json({ error: 'User not found' });
    res.status(201).json(result.value);
  } catch (err) {
    addressError(err, res, next);
  }
});

router.patch('/addresses/:addressId', requireAuth, async (req, res, next) => {
  try {
    const addressId = parseAddressId(req.params.addressId);
    const updates = addressRequestBody(req.body, { partial: true });
    const result = await withAddressTransaction(req.user.id, async (conn) => {
      const current = await selectAddress(conn, req.user.id, addressId, true);
      if (!current) return null;

      const latitude = Object.hasOwn(updates, 'latitude')
        ? updates.latitude
        : current.latitude;
      const longitude = Object.hasOwn(updates, 'longitude')
        ? updates.longitude
        : current.longitude;
      ensureCoordinatePair(latitude, longitude);

      if (updates.is_default === true) {
        await conn.query(
          `UPDATE user_addresses SET is_default = FALSE
            WHERE user_id = ? AND id <> ? AND is_default = TRUE`,
          [req.user.id, addressId],
        );
      }

      const columns = Object.keys(updates);
      const assignments = columns.map((column) => `\`${column}\` = ?`).join(', ');
      const values = columns.map((column) => updates[column]);
      await conn.query(
        `UPDATE user_addresses SET ${assignments} WHERE id = ? AND user_id = ?`,
        [...values, addressId, req.user.id],
      );
      return selectAddress(conn, req.user.id, addressId);
    });
    if (result.notFound || !result.value) {
      return res.status(404).json({ error: 'Address not found' });
    }
    res.json(result.value);
  } catch (err) {
    addressError(err, res, next);
  }
});

router.delete('/addresses/:addressId', requireAuth, async (req, res, next) => {
  try {
    const addressId = parseAddressId(req.params.addressId);
    const result = await withAddressTransaction(req.user.id, async (conn) => {
      const address = await selectAddress(conn, req.user.id, addressId, true);
      if (!address) return false;
      await conn.query(
        'DELETE FROM user_addresses WHERE id = ? AND user_id = ?',
        [addressId, req.user.id],
      );
      return true;
    });
    if (result.notFound || !result.value) {
      return res.status(404).json({ error: 'Address not found' });
    }
    res.status(204).end();
  } catch (err) {
    addressError(err, res, next);
  }
});

module.exports = router;
