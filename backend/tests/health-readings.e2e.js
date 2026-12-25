// Home health readings: adding, the reference ranges, the summary and who sees what.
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

async function register(label) {
  const response = await call('POST', '/auth/register', {
    body: { name: label, email: `${label}${tag}@test.local`, password: 'password123' },
  });
  if (response.status !== 201) throw new Error(`Could not create account: ${JSON.stringify(response)}`);
  ids.push(response.data.user.id);
  return response.data.token;
}

(async () => {
  const token = await register('readings');
  const other = await register('readingsother');

  let response = await call('GET', '/health-readings');
  check('a visitor cannot read', response.status === 401, JSON.stringify(response));

  const bad = [
    [{ kind: 'cholesterol', value: 180 }, 'an unknown kind'],
    [{ kind: 'glucose', value: 5 }, 'a blood sugar no meter shows'],
    [{ kind: 'glucose', value: 'abc' }, 'a value that is not a number'],
    [{ kind: 'glucose', value: 110, context: 'lunch' }, 'an unknown blood sugar context'],
    [{ kind: 'blood_pressure', value: 120 }, 'blood pressure without the second number'],
    [{ kind: 'blood_pressure', value: 80, value2: 120 }, 'blood pressure with the numbers swapped'],
    [{ kind: 'weight', value: 0 }, 'a weight of zero'],
    [{ kind: 'heart_rate', value: 72, measuredAt: '2026-13-40T99:00' }, 'a broken time'],
    [{ kind: 'heart_rate', value: 72, measuredAt: '2099-01-01T08:00' }, 'a time in the future'],
  ];
  for (const [body, what] of bad) {
    response = await call('POST', '/health-readings', { token, body });
    check(`${what} is refused`, response.status === 400, JSON.stringify(response));
  }

  response = await call('POST', '/health-readings', {
    token,
    body: { kind: 'glucose', value: 92, context: 'fasting', measuredAt: '2026-01-10T07:30' },
  });
  check('an old fasting reading is added', response.status === 201 && response.data.level === 'normal'
    && response.data.measuredAt === '2026-01-10T07:30', JSON.stringify(response));

  response = await call('POST', '/health-readings', { token, body: { kind: 'glucose', value: 130, context: 'fasting' } });
  check('a high fasting sugar is marked high', response.status === 201 && response.data.level === 'high', JSON.stringify(response));
  const sugarId = response.data.id;

  response = await call('POST', '/health-readings', { token, body: { kind: 'glucose', value: 130, context: 'after_meal' } });
  check('the same number after a meal is normal', response.data?.level === 'normal', JSON.stringify(response));

  response = await call('POST', '/health-readings', { token, body: { kind: 'glucose', value: 60 } });
  check('a low sugar is marked low, and the context defaults to random',
    response.data?.level === 'low' && response.data?.context === 'random', JSON.stringify(response));

  response = await call('POST', '/health-readings', { token, body: { kind: 'blood_pressure', value: 118, value2: 76 } });
  check('118/76 is normal', response.data?.level === 'normal', JSON.stringify(response));
  response = await call('POST', '/health-readings', { token, body: { kind: 'blood_pressure', value: '185', value2: '95', note: ' after work ' } });
  check('185/95 is very high, numbers as text are read, the note is trimmed',
    response.data?.level === 'very_high' && response.data?.value === 185 && response.data?.note === 'after work', JSON.stringify(response));

  response = await call('POST', '/health-readings', { token, body: { kind: 'weight', value: 72.46 } });
  check('weight has no range and keeps one decimal', response.data?.level === null && response.data?.value === 72.5, JSON.stringify(response));
  response = await call('POST', '/health-readings', { token, body: { kind: 'heart_rate', value: 72 } });
  check('a resting pulse of 72 is normal', response.data?.level === 'normal', JSON.stringify(response));

  response = await call('GET', '/health-readings', { token });
  check('the list has the recent readings, newest first', response.status === 200 && response.data.items.length === 7
    && response.data.items[0].kind === 'heart_rate', JSON.stringify(response.data?.items?.map((i) => i.kind)));
  const bp = response.data.summary.blood_pressure;
  check('the summary averages both blood pressure numbers', bp && bp.count === 2 && bp.average === 151.5 && bp.average2 === 85.5
    && bp.outOfRange === 1 && bp.latest.value === 185, JSON.stringify(bp));

  response = await call('GET', '/health-readings?kind=glucose&days=730', { token });
  check('filtering by kind over two years includes the old reading', response.data?.items.length === 4
    && response.data.items.every((i) => i.kind === 'glucose'), JSON.stringify(response.data?.items));
  response = await call('GET', '/health-readings?kind=sugar', { token });
  check('an unknown kind filter is refused', response.status === 400, JSON.stringify(response));

  response = await call('GET', '/health-readings', { token: other });
  check('another person sees none of them', response.data?.items.length === 0 && Object.keys(response.data.summary).length === 0,
    JSON.stringify(response));
  response = await call('DELETE', `/health-readings/${sugarId}`, { token: other });
  check('another person cannot delete one', response.status === 404, JSON.stringify(response));
  response = await call('DELETE', `/health-readings/${sugarId}`, { token });
  check('the owner deletes one', response.status === 204, JSON.stringify(response));
  response = await call('DELETE', `/health-readings/${sugarId}`, { token });
  check('deleting it again finds nothing', response.status === 404, JSON.stringify(response));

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
