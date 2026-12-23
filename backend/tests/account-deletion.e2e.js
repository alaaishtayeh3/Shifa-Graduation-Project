// A patient deleting their own account: checks, what is erased and what is kept.
// Run with the other suites on a throwaway database (see tests/run-all.js).
const path = require('path');
const ROOT = path.resolve(__dirname, '..');
require('dotenv').config({ path: path.join(ROOT, '.env') });
const pool = require('../src/config/db');

const BASE = process.env.TEST_API_URL || 'http://localhost:3000/api';
const tag = Math.floor(Math.random() * 1e9);
let failures = 0;
let total = 0;
const users = [];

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
  try {
    data = await response.json();
  } catch (_) {
    // A 204 response has no body.
  }
  return { status: response.status, data };
}

async function register(label) {
  const email = `${label}${tag}@test.local`;
  const response = await call('POST', '/auth/register', {
    body: { name: label, email, password: 'password123' },
  });
  if (response.status !== 201) throw new Error(`Could not create account: ${JSON.stringify(response)}`);
  users.push(email);
  return { ...response.data.user, token: response.data.token };
}

const ids = [];

async function count(table, column, id) {
  const [[{ n }]] = await pool.query(`SELECT COUNT(*) AS n FROM ${table} WHERE ${column} = ?`, [id]);
  return n;
}

(async () => {
  const patient = await register('selfdel');
  ids.push(patient.id);
  const token = patient.token;

  // Some personal data to erase.
  await call('POST', '/children', { token, body: { name: 'Child', birthDate: '2025-01-01' } });
  await call('POST', '/home-medicines', { token, body: { name: 'Syrup', expiryDate: '2030-01-01' } });
  await call('PATCH', '/profile', { token, body: { phone: '0599000000' } });
  const post = await call('POST', '/forum/posts', {
    token,
    body: { title: 'Drinking enough water', body: 'Drinking enough water during the day helps with tiredness.', category: 'tips' },
  });
  check('setup: personal data exists', (await count('children', 'user_id', patient.id)) === 1
    && (await count('home_medicines', 'user_id', patient.id)) === 1 && post.status === 201, JSON.stringify(post));

  let response = await call('DELETE', '/profile', { body: { confirm: 'DELETE', password: 'password123' } });
  check('signed-out is refused', response.status === 401, JSON.stringify(response));
  response = await call('DELETE', '/profile', { token, body: { password: 'password123' } });
  check('the confirmation word is required', response.status === 400, JSON.stringify(response));
  response = await call('DELETE', '/profile', { token, body: { confirm: 'DELETE' } });
  check('a password account must type its password', response.status === 400, JSON.stringify(response));
  response = await call('DELETE', '/profile', { token, body: { confirm: 'DELETE', password: 'wrong-password' } });
  check('a wrong password is refused', response.status === 401, JSON.stringify(response));
  check('nothing is erased after a refusal', (await count('children', 'user_id', patient.id)) === 1);

  response = await call('DELETE', '/profile', { token, body: { confirm: 'DELETE', password: 'password123' } });
  check('the account is deleted', response.status === 204, JSON.stringify(response));
  const [[row]] = await pool.query('SELECT name, email, phone, deleted_at AS deletedAt FROM users WHERE id = ?', [patient.id]);
  check('the name, email and phone are erased', row.name === 'حساب محذوف' && row.email.endsWith('@deleted.invalid') && row.phone === null && !!row.deletedAt, JSON.stringify(row));
  for (const table of ['children', 'home_medicines', 'forum_posts']) {
    check(`${table} rows are deleted`, (await count(table, 'user_id', patient.id)) === 0);
  }
  const [[audit]] = await pool.query("SELECT actor_name AS actor FROM audit_log WHERE action = 'self_deleted' AND actor_id = ?", [patient.id]);
  check('the deletion is in the activity log under the old name', audit && audit.actor === 'selfdel', JSON.stringify(audit));

  response = await call('GET', '/profile', { token });
  check('the old session no longer works', response.status === 401 || response.status === 403, JSON.stringify(response));
  response = await call('POST', '/auth/login', { body: { email: patient.email, password: 'password123' } });
  check('signing in again is impossible', response.status === 401, JSON.stringify(response));

  // Someone who only signs in with Google or Facebook has no password to type.
  const social = await register('selfdelsocial');
  ids.push(social.id);
  await pool.query("INSERT INTO user_identities (user_id, provider, provider_user_id) VALUES (?, 'google', ?)", [social.id, `g-${tag}`]);
  response = await call('DELETE', '/profile', { token: social.token, body: { confirm: 'DELETE' } });
  check('a social account is deleted with the confirmation alone', response.status === 204, JSON.stringify(response));
  check('its sign-in links are removed', (await count('user_identities', 'user_id', social.id)) === 0);

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((err) => {
    console.error(err);
    process.exitCode = 1;
  })
  .finally(async () => {
    if (ids.length) {
      await pool.query('DELETE FROM audit_log WHERE actor_id IN (?)', [ids]);
      await pool.query('DELETE FROM users WHERE id IN (?)', [ids]);
    }
    if (users.length) await pool.query('DELETE FROM users WHERE email IN (?)', [users]);
    await pool.end();
  });
