// "I forgot my password": the public request and how an administrator answers it.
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


(async () => {
  const patient = await register('forgot');
  const admin = await register('forgotadm');
  await pool.query("UPDATE users SET role = 'platform_admin' WHERE id = ?", [admin.id]);
  const A = admin.token;
  const mine = (rows) => (rows || []).filter((r) => r.userId === patient.id);

  let r = await call('POST', '/auth/password-reset-requests', { body: { email: 'not-an-email' } });
  check('a malformed email is refused', r.status === 400, JSON.stringify(r));
  r = await call('POST', '/auth/password-reset-requests', { body: { email: `nobody${tag}@test.local` } });
  check('an unknown email gets the same answer (no account lookup)', r.status === 202 && r.data.received === true, JSON.stringify(r));

  r = await call('POST', '/auth/password-reset-requests', { body: { email: patient.email.toUpperCase(), contact: '0599 111 222' } });
  check('a known email is accepted, in any letter case', r.status === 202, JSON.stringify(r));
  r = await call('POST', '/auth/password-reset-requests', { body: { email: patient.email } });
  check('asking twice is accepted', r.status === 202, JSON.stringify(r));

  r = await call('GET', '/platform-admin/password-reset-requests', { token: patient.token });
  check('a patient cannot list the requests', r.status === 403, JSON.stringify(r));
  r = await call('GET', '/platform-admin/password-reset-requests', { token: A });
  const open = mine(r.data);
  check('the administrator sees one open request with the contact kept',
    r.status === 200 && open.length === 1 && open[0].contact === '0599 111 222' && open[0].email === patient.email,
    JSON.stringify(r.data));

  r = await call('POST', `/platform-admin/users/${patient.id}/reset-password`, { token: A });
  check('a temporary password is made', r.status === 200 && typeof r.data.temporaryPassword === 'string', JSON.stringify(r));
  const temporary = r.data.temporaryPassword;
  r = await call('GET', '/platform-admin/password-reset-requests', { token: A });
  check('the new password closes the request', mine(r.data).length === 0, JSON.stringify(r.data));
  r = await call('POST', '/auth/login', { body: { email: patient.email, password: temporary } });
  check('the temporary password signs in', r.status === 200, JSON.stringify(r));

  // A request can also be closed without a new password (for example a mistake).
  await call('POST', '/auth/password-reset-requests', { body: { email: patient.email } });
  r = await call('GET', '/platform-admin/password-reset-requests', { token: A });
  const again = mine(r.data)[0];
  r = await call('POST', `/platform-admin/password-reset-requests/${again.id}/dismiss`, { token: A });
  check('a request can be dismissed', r.status === 204, JSON.stringify(r));
  r = await call('POST', `/platform-admin/password-reset-requests/${again.id}/dismiss`, { token: A });
  check('dismissing it twice is a 404', r.status === 404, JSON.stringify(r));

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((err) => {
    console.error(err);
    process.exitCode = 1;
  })
  .finally(async () => {
    if (users.length) {
      await pool.query('DELETE FROM audit_log WHERE actor_id IN (SELECT id FROM users WHERE email IN (?))', [users]);
      await pool.query('DELETE FROM users WHERE email IN (?)', [users]);
    }
    await pool.end();
  });
