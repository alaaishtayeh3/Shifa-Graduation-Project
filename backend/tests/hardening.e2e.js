// Security: headers, login rate limits, fresh roles, weak secret, CORS.
// Run all suites with `npm test` (see backend/README.md). Uses the database from .env and deletes
// everything it creates (users @test.local, "E2E ..." pharmacies and medicines).
const nodePath = require('path');
const ROOT = nodePath.resolve(__dirname, '..');
require('dotenv').config({ path: nodePath.join(ROOT, '.env') });
const { spawn } = require('child_process');
const jwt = require('jsonwebtoken');
const pool = require('../src/config/db');

const tag = Math.floor(Math.random() * 1e9);
let failures = 0;
let total = 0;
function check(name, ok, extra = '') {
  total++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${ok ? '' : '  -> ' + extra}`);
  if (!ok) failures++;
}

const children = [];
function start(port, env) {
  const child = spawn(process.execPath, ['src/server.js'], {
    cwd: ROOT,
    env: { ...process.env, PORT: String(port), ...env },
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  let output = '';
  child.stdout.on('data', (d) => (output += d));
  child.stderr.on('data', (d) => (output += d));
  children.push(child);
  return { child, output: () => output };
}
async function waitFor(port) {
  for (let i = 0; i < 40; i++) {
    try { if ((await fetch(`http://127.0.0.1:${port}/api/health`)).ok) return; } catch (e) { /* not up yet */ }
    await new Promise((r) => setTimeout(r, 250));
  }
  throw new Error(`server on ${port} did not start`);
}
const api = (port) => async (method, path, { body, token, headers = {} } = {}) => {
  const h = { ...headers };
  if (token) h.Authorization = `Bearer ${token}`;
  if (body !== undefined) h['Content-Type'] = 'application/json';
  const res = await fetch(`http://127.0.0.1:${port}/api${path}`, {
    method, headers: h, body: typeof body === 'string' ? body : body ? JSON.stringify(body) : undefined,
  });
  let data = null;
  try { data = await res.json(); } catch (e) { /* no body */ }
  return { status: res.status, data, headers: res.headers };
};

(async () => {
  // ---------- A: strict login limits ----------
  const A = start(3200, { AUTH_RATE_LIMIT_MAX: '8', AUTH_EMAIL_RATE_LIMIT_MAX: '3' });
  await waitFor(3200);
  const call = api(3200);
  const reg = async (name) => {
    const email = `${name}${tag}@test.local`;
    const r = await call('POST', '/auth/register', { body: { name, email, password: 'password123' } });
    return { email, token: r.data.token, id: r.data.user.id };
  };

  let r = await call('GET', '/health');
  check('no X-Powered-By header', !r.headers.has('x-powered-by'));
  check('security headers set (nosniff, frame, HSTS)', r.headers.get('x-content-type-options') === 'nosniff' && r.headers.has('x-frame-options') && r.headers.has('strict-transport-security'));
  check('photos can still be loaded from the app (cross-origin resource policy)', r.headers.get('cross-origin-resource-policy') === 'cross-origin', r.headers.get('cross-origin-resource-policy'));
  r = await call('POST', '/auth/login', { body: '{"email": ' });
  check('broken JSON body -> 400, not 500', r.status === 400 && /JSON/.test(r.data.error), r.status + JSON.stringify(r.data));

  const u1 = await reg('victim');
  const u2 = await reg('bystander');
  const login = (user, password) => call('POST', '/auth/login', { body: { email: user.email, password } });
  const wrong = [];
  for (let i = 0; i < 3; i++) wrong.push((await login(u1, 'wrong-password')).status);
  check('3 wrong passwords -> 401 each', wrong.every((s) => s === 401), wrong.join());
  r = await login(u1, 'password123');
  check('4th attempt on that account is blocked even with the right password (429)', r.status === 429 && /account/.test(r.data.error) && Number(r.headers.get('retry-after')) > 0, r.status + JSON.stringify(r.data));
  r = await call('POST', '/auth/login', { body: { email: u1.email.toUpperCase(), password: 'password123' } });
  check('changing the email case does not get around the limit', r.status === 429, r.status);
  r = await login(u2, 'password123');
  check('a different account can still log in', r.status === 200, r.status);
  r = await login(u2, 'password123');
  check('9th register/login request from this device (limit 8) -> 429 "device"', r.status === 429 && /device/.test(r.data.error), r.status + JSON.stringify(r.data));

  // ---------- role/token freshness ----------
  A.child.kill();

  const A2 = start(3201, {});
  await waitFor(3201);
  const call2 = api(3201);
  const email3 = `freshrole${tag}@test.local`;
  const reg3 = await call2('POST', '/auth/register', { body: { name: 'Fresh', email: email3, password: 'password123' } });
  const token3 = reg3.data.token;
  const id3 = reg3.data.user.id;
  r = await call2('GET', '/platform-admin/stats', { token: token3 });
  check('patient token -> platform stats 403', r.status === 403, r.status);
  await pool.query("UPDATE users SET role = 'platform_admin' WHERE id = ?", [id3]);
  r = await call2('GET', '/platform-admin/stats', { token: token3 });
  check('role changed in the database -> the SAME token works at once (no re-login)', r.status === 200, r.status);
  await pool.query("UPDATE users SET role = 'patient' WHERE id = ?", [id3]);
  r = await call2('GET', '/platform-admin/stats', { token: token3 });
  check('role removed -> the same token is refused at once', r.status === 403, r.status);
  r = await call2('GET', '/auth/me', { token: token3 });
  check('/auth/me shows the current role', r.status === 200 && r.data.role === 'patient', JSON.stringify(r.data));
  r = await call2('GET', '/auth/me', { token: jwt.sign({ id: id3, role: 'platform_admin' }, 'some-other-secret-value-1234') });
  check('token signed with another secret -> 401', r.status === 401, r.status);
  r = await call2('GET', '/auth/me', { token: jwt.sign({ id: id3 }, process.env.JWT_SECRET, { expiresIn: -10 }) });
  check('expired token -> 401', r.status === 401, r.status);
  await pool.query('DELETE FROM users WHERE id = ?', [id3]);
  r = await call2('GET', '/auth/me', { token: token3 });
  check('token of a deleted account -> 401', r.status === 401 && /no longer exists/.test(r.data.error), r.status + JSON.stringify(r.data));
  r = await call2('GET', '/medicines');
  check('public endpoints still work without a token', r.status === 200, r.status);
  A2.child.kill();

  // ---------- B: refuses weak secrets ----------
  for (const [label, secret] of [['placeholder "change-me"', 'change-me'], ['too short', 'abc123'], ['empty', '']]) {
    const B = start(3202, { JWT_SECRET: secret });
    const code = await new Promise((resolve) => B.child.on('exit', resolve));
    check(`server refuses to start with a ${label} JWT_SECRET (exit code 1, explains why)`, code === 1 && /JWT_SECRET/.test(B.output()), `${code} ${B.output()}`);
  }

  // ---------- C: restricted CORS ----------
  const C = start(3203, { CORS_ORIGINS: 'http://allowed.test, http://also-allowed.test' });
  await waitFor(3203);
  const call3 = api(3203);
  r = await call3('GET', '/health', { headers: { Origin: 'http://allowed.test' } });
  check('allowed website gets CORS access', r.headers.get('access-control-allow-origin') === 'http://allowed.test', r.headers.get('access-control-allow-origin'));
  r = await call3('GET', '/health', { headers: { Origin: 'http://also-allowed.test' } });
  check('second allowed website (list with a space) works', r.headers.get('access-control-allow-origin') === 'http://also-allowed.test');
  r = await call3('GET', '/health', { headers: { Origin: 'http://evil.test' } });
  check('other websites get no CORS access', !r.headers.has('access-control-allow-origin'), r.headers.get('access-control-allow-origin'));
  C.child.kill();

  // ---------- D: open CORS when not configured ----------
  const D = start(3204, { CORS_ORIGINS: '' });
  await waitFor(3204);
  r = await api(3204)('GET', '/health', { headers: { Origin: 'http://anything.test' } });
  check('CORS_ORIGINS empty -> any origin allowed (development)', r.headers.get('access-control-allow-origin') === '*', r.headers.get('access-control-allow-origin'));
  D.child.kill();

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((e) => { console.error(e); process.exitCode = 1; })
  .finally(async () => {
    for (const c of children) c.kill();
    await pool.query("DELETE FROM users WHERE email LIKE '%@test.local'");
    const [[left]] = await pool.query('SELECT (SELECT COUNT(*) FROM users) users');
    console.log('after cleanup:', JSON.stringify(left));
    await pool.end();
  });
