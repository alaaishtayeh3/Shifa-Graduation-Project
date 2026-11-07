// Authenticated password changes and social-only account behavior.
const crypto = require('crypto');
const path = require('path');
const bcrypt = require('bcryptjs');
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
  try { data = await response.json(); } catch (_) {}
  return { status: response.status, data };
}

async function register(label, password = 'password123') {
  const email = `${label}${tag}@test.local`;
  const result = await call('POST', '/auth/register', {
    body: { name: label, email, password },
  });
  if (result.status !== 201) throw new Error(`Could not create test account: ${JSON.stringify(result)}`);
  users.push(email);
  return { ...result.data.user, email, token: result.data.token };
}

(async () => {
  const endpoint = '/profile/change-password';
  let response = await call('POST', endpoint, {
    body: { currentPassword: 'password123', newPassword: 'newPassword123' },
  });
  check('password change requires authentication', response.status === 401, JSON.stringify(response));

  const local = await register('change-password-local-');
  response = await call('POST', endpoint, {
    token: local.token,
    body: { currentPassword: 'wrongPassword', newPassword: 'newPassword123' },
  });
  check('wrong current password is rejected', response.status === 401, JSON.stringify(response));

  for (const [label, newPassword] of [
    ['too short', 'short7'],
    ['non-string', 12345678],
    ['over bcrypt limit', 'é'.repeat(37)],
  ]) {
    response = await call('POST', endpoint, {
      token: local.token,
      body: { currentPassword: 'password123', newPassword },
    });
    check(`${label} new password is rejected`, response.status === 400, JSON.stringify(response));
  }

  response = await call('POST', endpoint, {
    token: local.token,
    body: { currentPassword: 'password123', newPassword: 'password123' },
  });
  check('same current and new password is rejected', response.status === 400, JSON.stringify(response));

  response = await call('POST', endpoint, {
    token: local.token,
    body: { currentPassword: 'password123', newPassword: 'changedPassword456' },
  });
  check('valid password change succeeds without exposing sensitive fields', response.status === 200 && response.data.message === 'Password changed successfully' && !Object.keys(response.data).some((key) => /password|hash|token/i.test(key)), JSON.stringify(response));

  const newLogin = await call('POST', '/auth/login', {
    body: { email: local.email, password: 'changedPassword456' },
  });
  check('new password can log in', newLogin.status === 200, JSON.stringify(newLogin));
  const oldLogin = await call('POST', '/auth/login', {
    body: { email: local.email, password: 'password123' },
  });
  check('old password can no longer log in', oldLogin.status === 401, JSON.stringify(oldLogin));

  response = await call('POST', endpoint, {
    token: local.token,
    body: { userId: local.id, currentPassword: 'changedPassword456', newPassword: 'anotherPassword789' },
  });
  check('client-supplied userId is rejected', response.status === 400, JSON.stringify(response));

  const social = await register('change-password-social-');
  const unknownHash = await bcrypt.hash(crypto.randomBytes(32).toString('hex'), 10);
  await pool.query('UPDATE users SET password_hash = ? WHERE id = ?', [unknownHash, social.id]);
  await pool.query(
    'INSERT INTO user_identities (user_id, provider, provider_user_id) VALUES (?, ?, ?)',
    [social.id, 'google', `social-only-${tag}`],
  );
  response = await call('POST', endpoint, {
    token: social.token,
    body: { currentPassword: 'password123', newPassword: 'newPassword123' },
  });
  const [identityRows] = await pool.query(
    'SELECT id FROM user_identities WHERE user_id = ? AND provider = ?',
    [social.id, 'google'],
  );
  check('social-only account without a known local password is rejected and identity stays linked', response.status === 401 && /current password/i.test(response.data.error) && identityRows.length === 1, JSON.stringify({ status: response.status, identities: identityRows.length }));

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((err) => { console.error(err); process.exitCode = 1; })
  .finally(async () => {
    if (users.length) await pool.query('DELETE FROM users WHERE email IN (?)', [users]);
    await pool.end();
  });
