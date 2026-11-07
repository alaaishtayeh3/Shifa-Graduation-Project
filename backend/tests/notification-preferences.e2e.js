// Notification preference defaults, validation, authentication and ownership.
const path = require('path');
const ROOT = path.resolve(__dirname, '..');
require('dotenv').config({ path: path.join(ROOT, '.env') });
const pool = require('../src/config/db');

const BASE = process.env.TEST_API_URL || 'http://localhost:3000/api';
const tag = Math.floor(Math.random() * 1e9);
let failures = 0;
let total = 0;
const users = [];
const defaults = {
  order_updates: true,
  medication_reminders: true,
  medicine_availability: false,
  promotions: false,
};

function check(name, ok, extra = '') {
  total++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${ok ? '' : `  -> ${extra}`}`);
  if (!ok) failures++;
}

async function call(method, route, { body, token } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  const response = await fetch(`${BASE}${route}`, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  let data = null;
  try { data = await response.json(); } catch (_) {}
  return { status: response.status, data };
}

async function register(label) {
  const email = `${label}${tag}@test.local`;
  const result = await call('POST', '/auth/register', {
    body: { name: label, email, password: 'password123' },
  });
  if (result.status !== 201) throw new Error(`Could not create test account: ${JSON.stringify(result)}`);
  users.push(email);
  return { ...result.data.user, token: result.data.token };
}

(async () => {
  const pathName = '/profile/notification-preferences';
  let response = await call('GET', pathName);
  check('preferences GET requires authentication', response.status === 401, JSON.stringify(response));
  response = await call('PATCH', pathName, { body: { promotions: true } });
  check('preferences PATCH requires authentication', response.status === 401, JSON.stringify(response));

  const owner = await register('notification-owner-');
  const other = await register('notification-other-');
  response = await call('GET', pathName, { token: owner.token });
  check('new user receives safe defaults and creates one row', response.status === 200 && JSON.stringify(response.data) === JSON.stringify(defaults), JSON.stringify(response));

  for (const field of Object.keys(defaults)) {
    await call('PATCH', pathName, { token: owner.token, body: defaults });
    const desired = !defaults[field];
    response = await call('PATCH', pathName, { token: owner.token, body: { [field]: desired } });
    check(`patches ${field} independently`, response.status === 200 && response.data[field] === desired, JSON.stringify(response));
    const current = await call('GET', pathName, { token: owner.token });
    check(`independent ${field} patch preserves other preferences`, current.status === 200 && Object.keys(defaults).every((key) => current.data[key] === (key === field ? desired : defaults[key])), JSON.stringify(current));
  }

  response = await call('PATCH', pathName, {
    token: owner.token,
    body: { order_updates: false, medication_reminders: false, medicine_availability: true, promotions: true },
  });
  check('patches several preferences together', response.status === 200 && Object.values(response.data).every((value) => value === true || value === false) && response.data.order_updates === false && response.data.medication_reminders === false && response.data.medicine_availability === true && response.data.promotions === true, JSON.stringify(response));

  for (const [label, body] of [
    ['string value', { promotions: 'true' }],
    ['numeric value', { promotions: 1 }],
    ['null value', { promotions: null }],
    ['unknown field', { userId: other.id }],
    ['empty patch', {}],
    ['array body', []],
  ]) {
    response = await call('PATCH', pathName, { token: owner.token, body });
    check(`${label} is rejected`, response.status === 400, JSON.stringify(response));
  }

  const parallel = await Promise.all(Array.from({ length: 8 }, (_, index) => call('GET', pathName, { token: other.token })));
  const [counts] = await pool.query('SELECT COUNT(*) AS total FROM user_notification_preferences WHERE user_id = ?', [other.id]);
  check('concurrent first reads create exactly one preference row', parallel.every((item) => item.status === 200) && counts[0].total === 1, JSON.stringify({ statuses: parallel.map((item) => item.status), count: counts[0].total }));

  response = await call('PATCH', pathName, { token: owner.token, body: { promotions: false } });
  const otherPrefs = await call('GET', pathName, { token: other.token });
  check('users can read and change only their own preferences', response.status === 200 && otherPrefs.status === 200 && otherPrefs.data.promotions === false && otherPrefs.data.order_updates === true, JSON.stringify({ response, otherPrefs }));
  response = await call('PATCH', pathName, { token: owner.token, body: { userId: other.id, promotions: true } });
  check('client cannot supply another user id', response.status === 400, JSON.stringify(response));

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((err) => { console.error(err); process.exitCode = 1; })
  .finally(async () => {
    if (users.length) await pool.query('DELETE FROM users WHERE email IN (?)', [users]);
    await pool.end();
  });
