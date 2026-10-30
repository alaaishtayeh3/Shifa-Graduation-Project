// Sign in with Google and Facebook. The providers are faked by a small server on port 3301,
// which `npm test` points the API at (see run-all.js), so no real accounts are needed.
// Run all suites with `npm test` (see backend/README.md). Uses the database from .env and deletes
// everything it creates (users @test.local).
const nodePath = require('path');
const ROOT = nodePath.resolve(__dirname, '..');
require('dotenv').config({ path: nodePath.join(ROOT, '.env') });
const http = require('http');
const crypto = require('crypto');
const { spawn } = require('child_process');
const jwt = require('jsonwebtoken');
const pool = require('../src/config/db');

const BASE = process.env.TEST_API_URL || 'http://127.0.0.1:3300/api';
const CLIENT_ID = 'test-google-client.apps.test';
const FB_APP = 'test-fb-app';
const tag = Math.floor(Math.random() * 1e9);
let failures = 0;
let total = 0;

function check(name, ok, extra = '') {
  total++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${ok ? '' : '  -> ' + extra}`);
  if (!ok) failures++;
}

async function call(method, path, { body, token, base = BASE } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body) headers['Content-Type'] = 'application/json';
  const res = await fetch(base + path, { method, headers, body: body ? JSON.stringify(body) : undefined });
  return { status: res.status, data: await res.json() };
}

async function cleanup() {
  await pool.query("DELETE FROM users WHERE email LIKE '%@test.local'");
  const [[left]] = await pool.query(
    'SELECT (SELECT COUNT(*) FROM users) users, (SELECT COUNT(*) FROM user_identities) identities',
  );
  console.log('after cleanup:', JSON.stringify(left));
}

// ---------- fake Google and Facebook ----------
const goodKey = crypto.generateKeyPairSync('rsa', { modulusLength: 2048 });
const otherKey = crypto.generateKeyPairSync('rsa', { modulusLength: 2048 });
const jwk = { ...goodKey.publicKey.export({ format: 'jwk' }), kid: 'test-key', alg: 'RS256', use: 'sig' };
const facebookTokens = new Map(); // access token -> { app_id, valid, profile }

function googleToken(claims = {}, { key = goodKey.privateKey, kid = 'test-key' } = {}) {
  return jwt.sign(
    {
      iss: 'https://accounts.google.com',
      aud: CLIENT_ID,
      email_verified: true,
      exp: Math.floor(Date.now() / 1000) + 3600,
      ...claims,
    },
    key,
    { algorithm: 'RS256', keyid: kid },
  );
}

const provider = http.createServer((req, res) => {
  const url = new URL(req.url, 'http://x');
  const send = (status, body) => {
    res.writeHead(status, { 'Content-Type': 'application/json', 'Cache-Control': 'max-age=60' });
    res.end(JSON.stringify(body));
  };
  if (url.pathname === '/certs') return send(200, { keys: [jwk] });
  if (url.pathname === '/graph/debug_token') {
    const t = facebookTokens.get(url.searchParams.get('input_token'));
    const appToken = url.searchParams.get('access_token');
    if (appToken !== `${FB_APP}|test-fb-secret`) return send(400, { error: { message: 'bad app token' } });
    return send(200, { data: t ? { app_id: t.app_id, is_valid: t.valid } : { is_valid: false } });
  }
  if (url.pathname === '/graph/me') {
    const t = facebookTokens.get(url.searchParams.get('access_token'));
    return t ? send(200, t.profile) : send(400, { error: { message: 'bad token' } });
  }
  return send(404, {});
});

function fbToken(profile, { app_id = FB_APP, valid = true } = {}) {
  const token = `fb-${crypto.randomBytes(8).toString('hex')}`;
  facebookTokens.set(token, { app_id, valid, profile });
  return token;
}

(async () => {
  await new Promise((resolve) => provider.listen(3301, '127.0.0.1', resolve));

  let r = await call('GET', '/auth/providers');
  check(
    'providers lists both buttons as enabled with their public ids',
    r.status === 200 && r.data.google.enabled && r.data.google.clientId === CLIENT_ID &&
      r.data.facebook.enabled && r.data.facebook.appId === FB_APP,
    JSON.stringify(r.data),
  );
  check('the app secret is never exposed', !JSON.stringify(r.data).includes('test-fb-secret'));

  // ---------- Google ----------
  const gEmail = `gnew${tag}@test.local`;
  const gSub = `google-sub-${tag}`;
  r = await call('POST', '/auth/google', { body: { idToken: googleToken({ sub: gSub, email: gEmail, name: 'Gina Google' }) } });
  check('new Google user -> 200 with a token and a patient account', r.status === 200 && r.data.token && r.data.user.role === 'patient' && r.data.user.email === gEmail && r.data.user.name === 'Gina Google', JSON.stringify(r.data));
  const gId = r.data.user && r.data.user.id;
  const gToken = r.data.token;
  r = await call('GET', '/auth/me', { token: gToken });
  check('the returned token works on /auth/me', r.status === 200 && r.data.email === gEmail, JSON.stringify(r.data));

  r = await call('POST', '/auth/google', { body: { idToken: googleToken({ sub: gSub, email: gEmail, name: 'Gina Google' }) } });
  check('signing in again gives the same account', r.status === 200 && r.data.user.id === gId, JSON.stringify(r.data));
  const [[{ n: identityCount }]] = await pool.query('SELECT COUNT(*) n FROM user_identities WHERE user_id = ?', [gId]);
  check('only one identity row is stored for it', identityCount === 1, identityCount);

  r = await call('POST', '/auth/login', { body: { email: gEmail, password: 'password123' } });
  check('a Google-created account cannot be entered with a guessed password', r.status === 401, r.status);

  // an existing password account is linked by email
  const pwEmail = `gexisting${tag}@test.local`;
  const reg = await call('POST', '/auth/register', { body: { name: 'Existing', email: pwEmail, password: 'password123' } });
  r = await call('POST', '/auth/google', { body: { idToken: googleToken({ sub: `google-sub-b-${tag}`, email: pwEmail, name: 'Someone Else' }) } });
  check('Google with the email of a password account -> same account, no duplicate', r.status === 200 && r.data.user.id === reg.data.user.id, JSON.stringify(r.data));
  r = await call('POST', '/auth/login', { body: { email: pwEmail, password: 'password123' } });
  check('the password still works after linking', r.status === 200, r.status);

  // staff accounts are never linked automatically
  const staffEmail = `gstaff${tag}@test.local`;
  const staff = await call('POST', '/auth/register', { body: { name: 'Staff', email: staffEmail, password: 'password123' } });
  await pool.query("UPDATE users SET role = 'platform_admin' WHERE id = ?", [staff.data.user.id]);
  r = await call('POST', '/auth/google', { body: { idToken: googleToken({ sub: `google-sub-c-${tag}`, email: staffEmail }) } });
  check('Google with a staff email -> 403, not linked', r.status === 403, r.status + JSON.stringify(r.data));
  const [[{ n: staffLinks }]] = await pool.query('SELECT COUNT(*) n FROM user_identities WHERE user_id = ?', [staff.data.user.id]);
  check('no identity was attached to the staff account', staffLinks === 0, staffLinks);

  // bad tokens
  const bad = {
    'a token for another app': googleToken({ sub: 'x1', email: `x1${tag}@test.local`, aud: 'someone-elses-client' }),
    'a token signed with the wrong key': googleToken({ sub: 'x2', email: `x2${tag}@test.local` }, { key: otherKey.privateKey }),
    'an unknown key id': googleToken({ sub: 'x3', email: `x3${tag}@test.local` }, { kid: 'rotated-away' }),
    'an expired token': googleToken({ sub: 'x4', email: `x4${tag}@test.local`, exp: Math.floor(Date.now() / 1000) - 3600 }),
    'a wrong issuer': googleToken({ sub: 'x5', email: `x5${tag}@test.local`, iss: 'https://evil.example' }),
    'an unverified email': googleToken({ sub: 'x6', email: `x6${tag}@test.local`, email_verified: false }),
    'garbage': 'not-a-jwt',
  };
  for (const [label, idToken] of Object.entries(bad)) {
    r = await call('POST', '/auth/google', { body: { idToken } });
    check(`Google: ${label} -> 401`, r.status === 401, r.status + JSON.stringify(r.data));
  }
  const unsigned = jwt.sign({ sub: 'x7', email: `x7${tag}@test.local`, aud: CLIENT_ID, iss: 'https://accounts.google.com', email_verified: true }, '', { algorithm: 'none' });
  r = await call('POST', '/auth/google', { body: { idToken: unsigned } });
  check('Google: an unsigned (alg none) token -> 401', r.status === 401, r.status);
  r = await call('POST', '/auth/google', { body: {} });
  check('Google: missing idToken -> 400', r.status === 400, r.status);
  const [[{ n: leaked }]] = await pool.query("SELECT COUNT(*) n FROM users WHERE email LIKE ?", [`x_${tag}@test.local`]);
  check('rejected tokens created no accounts', leaked === 0, leaked);

  // ---------- Facebook ----------
  const fEmail = `fnew${tag}@test.local`;
  const fId = `fb-user-${tag}`;
  r = await call('POST', '/auth/facebook', { body: { accessToken: fbToken({ id: fId, name: 'Fadi Facebook', email: fEmail }) } });
  check('new Facebook user -> 200 with a token and a patient account', r.status === 200 && r.data.token && r.data.user.role === 'patient' && r.data.user.email === fEmail && r.data.user.name === 'Fadi Facebook', JSON.stringify(r.data));
  const fUser = r.data.user && r.data.user.id;
  r = await call('POST', '/auth/facebook', { body: { accessToken: fbToken({ id: fId, name: 'Fadi Facebook', email: fEmail }) } });
  check('Facebook: signing in again gives the same account', r.status === 200 && r.data.user.id === fUser, JSON.stringify(r.data));

  r = await call('POST', '/auth/facebook', { body: { accessToken: fbToken({ id: `fb-b-${tag}`, name: 'Linked', email: pwEmail }) } });
  check('Facebook with the email of a password account -> same account', r.status === 200 && r.data.user.id === reg.data.user.id, JSON.stringify(r.data));
  r = await call('POST', '/auth/facebook', { body: { accessToken: fbToken({ id: `fb-c-${tag}`, name: 'Staff', email: staffEmail }) } });
  check('Facebook with a staff email -> 403', r.status === 403, r.status);

  r = await call('POST', '/auth/facebook', { body: { accessToken: fbToken({ id: 'o1', name: 'Other', email: `o1${tag}@test.local` }, { app_id: 'another-app' }) } });
  check('Facebook: a token issued to another app -> 401', r.status === 401, r.status + JSON.stringify(r.data));
  r = await call('POST', '/auth/facebook', { body: { accessToken: fbToken({ id: 'o2', name: 'Other', email: `o2${tag}@test.local` }, { valid: false }) } });
  check('Facebook: an expired/invalid token -> 401', r.status === 401, r.status);
  r = await call('POST', '/auth/facebook', { body: { accessToken: 'never-issued' } });
  check('Facebook: an unknown token -> 401', r.status === 401, r.status);
  r = await call('POST', '/auth/facebook', { body: { accessToken: fbToken({ id: 'o3', name: 'No Email' }) } });
  check('Facebook: an account without an email -> 400 with an explanation', r.status === 400 && /email/i.test(r.data.error), r.status + JSON.stringify(r.data));
  r = await call('POST', '/auth/facebook', { body: {} });
  check('Facebook: missing accessToken -> 400', r.status === 400, r.status);

  // two sign-ins for the same brand-new person at once must end up with one account
  const raceEmail = `race${tag}@test.local`;
  const raceId = `fb-race-${tag}`;
  const both = await Promise.all([1, 2].map(() =>
    call('POST', '/auth/facebook', { body: { accessToken: fbToken({ id: raceId, name: 'Racer', email: raceEmail }) } })));
  const [[{ n: raceUsers }]] = await pool.query('SELECT COUNT(*) n FROM users WHERE email = ?', [raceEmail]);
  check('simultaneous first sign-ins -> one account', raceUsers === 1 && both.every((x) => x.status === 200 && x.data.user.id === both[0].data.user.id), JSON.stringify(both.map((x) => [x.status, x.data.error])));

  // ---------- a server with no provider set up ----------
  const bare = spawn(process.execPath, ['src/server.js'], {
    cwd: ROOT,
    env: { ...process.env, PORT: '3302', GOOGLE_CLIENT_IDS: '', FACEBOOK_APP_ID: '', FACEBOOK_APP_SECRET: '' },
    stdio: 'ignore',
  });
  try {
    const bareBase = 'http://127.0.0.1:3302/api';
    for (let i = 0; i < 40; i++) {
      try { if ((await fetch(`${bareBase}/health`)).ok) break; } catch (e) { /* not up yet */ }
      await new Promise((x) => setTimeout(x, 250));
    }
    r = await call('GET', '/auth/providers', { base: bareBase });
    check('unconfigured server reports both providers disabled', !r.data.google.enabled && !r.data.facebook.enabled, JSON.stringify(r.data));
    r = await call('POST', '/auth/google', { base: bareBase, body: { idToken: googleToken({ sub: 'u1', email: `u1${tag}@test.local` }) } });
    check('unconfigured server: Google -> 501', r.status === 501, r.status);
    r = await call('POST', '/auth/facebook', { base: bareBase, body: { accessToken: 'whatever' } });
    check('unconfigured server: Facebook -> 501', r.status === 501, r.status);
  } finally {
    bare.kill();
  }

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((e) => { console.error(e); process.exitCode = 1; })
  .finally(async () => { provider.close(); await cleanup(); await pool.end(); });
