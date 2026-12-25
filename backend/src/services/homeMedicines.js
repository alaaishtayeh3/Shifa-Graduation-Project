const { isValidDate, daysBetween } = require('./time');

// Within this many days of the expiry date a medicine counts as "expiring soon".
const SOON_DAYS = 30;
const MAX_PER_USER = 100;

// expired | soon | ok, and the days left from `today` (negative once it has expired).
function expiryStatus(today, expiryDate) {
  const daysLeft = daysBetween(today, expiryDate);
  const status = daysLeft < 0 ? 'expired' : daysLeft <= SOON_DAYS ? 'soon' : 'ok';
  return { status, daysLeft };
}

function text(value, max) {
  if (value === undefined || value === null) return { value: null };
  if (typeof value !== 'string') return { error: 'must be text' };
  const trimmed = value.trim();
  if (trimmed.length > max) return { error: `must be at most ${max} characters` };
  return { value: trimmed || null };
}

// Checks the body of a create or update. Returns { error } or { values }.
function validate(body) {
  const b = body || {};
  const name = typeof b.name === 'string' ? b.name.trim() : '';
  if (!name || name.length > 160) return { error: 'name is required (up to 160 characters)' };
  if (!isValidDate(b.expiryDate)) return { error: 'expiryDate must look like 2026-01-31' };
  const values = { name, expiryDate: b.expiryDate };
  for (const [key, max] of [['strength', 100], ['quantity', 60], ['notes', 255]]) {
    const result = text(b[key], max);
    if (result.error) return { error: `${key} ${result.error}` };
    values[key] = result.value;
  }
  return { values };
}

module.exports = { SOON_DAYS, MAX_PER_USER, expiryStatus, validate };
