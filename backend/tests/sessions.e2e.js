// Signing out on every device: older tokens stop working, the asking device keeps going.
// Run with the other suites on a throwaway database (see tests/run-all.js).
const path = require('path');
const ROOT = path.resolve(__dirname, '..');
require('dotenv').config({ path: path.join(ROOT, '.env') });
const pool = require('../src/config/db');

const BASE = process.env.TEST_API_URL || 'http://localhost:3000/api';
const tag = Math.floor(Math.random() * 1e9);
let failures = 0;
let total = 0;
const ids = [];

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
    // No body.
  }
  return { status: response.status, data };
}

(async () => {
  const email = `sessions${tag}@test.local`;
  const created = await call('POST', '/auth/register', {
    body: { name: 'Sessions', email, password: 'password123' },
  });
  if (created.status !== 201) throw new Error(`Could not create account: ${JSON.stringify(created)}`);
  ids.push(created.data.user.id);
  const laptop = created.data.token;
  const phone = (await call('POST', '/auth/login', { body: { email, password: 'password123' } })).data.token;

  check('both devices are signed in', (await call('GET', '/auth/me', { token: laptop })).status === 200
    && (await call('GET', '/auth/me', { token: phone })).status === 200);

  let response = await call('POST', '/profile/sign-out-everywhere');
  check('a visitor cannot ask', response.status === 401, JSON.stringify(response));

  response = await call('POST', '/profile/sign-out-everywhere', { token: laptop });
  check('signing out everywhere answers with a new token', response.status === 200 && typeof response.data?.token === 'string',
    JSON.stringify(response));
  const fresh = response.data?.token;

  response = await call('GET', '/auth/me', { token: phone });
  check('the other device is signed out', response.status === 401, JSON.stringify(response));
  response = await call('GET', '/auth/me', { token: laptop });
  check('the old token of the asking device stops too', response.status === 401, JSON.stringify(response));
  response = await call('GET', '/auth/me', { token: fresh });
  check('the new token works', response.status === 200 && response.data?.email === email, JSON.stringify(response));

  response = await call('POST', '/auth/login', { body: { email, password: 'password123' } });
  check('signing in again works', response.status === 200, JSON.stringify(response));
  response = await call('GET', '/profile', { token: response.data?.token });
  check('and the new sign-in reaches the account', response.status === 200, JSON.stringify(response));

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((err) => {
    console.error(err);
    process.exitCode = 1;
  })
  .finally(async () => {
    if (ids.length) await pool.query('DELETE FROM users WHERE id IN (?)', [ids]);
    await pool.end();
  });
