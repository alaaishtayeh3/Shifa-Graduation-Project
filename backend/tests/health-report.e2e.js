// The monthly health report: readings, doses, vaccines and the written summary.
// Run with the other suites on a throwaway database (see tests/run-all.js), where the
// assistant runs in demo mode, so the summary is the rule-written one.
const path = require('path');
const ROOT = path.resolve(__dirname, '..');
require('dotenv').config({ path: path.join(ROOT, '.env') });
const pool = require('../src/config/db');
const { palestineNow, addDays } = require('../src/services/time');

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
  const token = await register('report');
  const today = palestineNow().date;
  const month = today.slice(0, 7);
  const monthStart = `${month}-01`;
  // Five days of the reminder fall inside this month, or fewer early in the month.
  const start = addDays(today, -4) < monthStart ? monthStart : addDays(today, -4);
  const days = Math.round((new Date(today) - new Date(start)) / 86400000) + 1;
  const yesterday = addDays(today, -1);
  // Today's readings are taken a few minutes before now, so they are never in the future.
  const nowMinutes = palestineNow().minutes;
  const ago = (k) => {
    const m = Math.max(0, nowMinutes - k);
    return `${today}T${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;
  };

  let response = await call('GET', '/health-report');
  check('a visitor cannot read a report', response.status === 401, JSON.stringify(response));

  response = await call('GET', '/health-report', { token });
  check('an empty month says nothing was recorded', response.status === 200 && response.data.month === month
    && response.data.highlights.some((h) => h.code === 'nothing_recorded') && response.data.medicines.rate === null,
  JSON.stringify(response.data));
  response = await call('POST', '/health-report/summary', { token, body: {} });
  check('the summary of an empty month invites recording', response.status === 200 && response.data.ai === false
    && response.data.summary.includes('لا توجد'), JSON.stringify(response));

  for (const [month2, what] of [['2026-13', 'a broken month'], ['2099-01', 'a future month'], ['2020-01', 'a month too long ago']]) {
    response = await call('GET', `/health-report?month=${month2}`, { token });
    check(`${what} is refused`, response.status === 400, JSON.stringify(response));
  }

  // A month of data.
  const add = (body) => call('POST', '/health-readings', { token, body });
  await add({ kind: 'blood_pressure', value: 115, value2: 75, measuredAt: ago(5) });
  await add({ kind: 'blood_pressure', value: 185, value2: 100, measuredAt: ago(4) });
  await add({ kind: 'glucose', value: 95, context: 'fasting', measuredAt: ago(3) });
  await add({ kind: 'glucose', value: 60, context: 'random', measuredAt: ago(2) });
  await add({ kind: 'weight', value: 80, measuredAt: start === today ? ago(6) : `${start}T07:00` });
  await add({ kind: 'weight', value: 77.5, measuredAt: ago(1) });
  if (monthStart !== today) await add({ kind: 'heart_rate', value: 70, measuredAt: `${addDays(monthStart, -1)}T07:00` });

  const reminder = await call('POST', '/reminders', {
    token,
    body: { medicineName: 'Metformin', dosage: 'tablet', times: ['08:00', '20:00'], startDate: start },
  });
  check('setup: a reminder twice a day', reminder.status === 201, JSON.stringify(reminder));
  const rid = reminder.data?.id;
  await call('POST', `/reminders/${rid}/doses`, { token, body: { time: '08:00', status: 'taken', date: today } });
  if (yesterday >= start) {
    await call('POST', `/reminders/${rid}/doses`, { token, body: { time: '08:00', status: 'taken', date: yesterday } });
    await call('POST', `/reminders/${rid}/doses`, { token, body: { time: '20:00', status: 'skipped', date: yesterday } });
  }
  const taken = yesterday >= start ? 2 : 1;
  const skipped = yesterday >= start ? 1 : 0;
  await call('POST', '/children', { token, body: { name: 'Kid', birthDate: addDays(today, -400), sex: 'male' } });

  response = await call('GET', `/health-report?month=${month}`, { token });
  const report = response.data;
  check('the report answers', response.status === 200, JSON.stringify(response));
  const bp = report.readings.blood_pressure;
  check('blood pressure is averaged with both numbers and the very high one counted',
    bp.count === 2 && bp.average === 150 && bp.average2 === 87.5 && bp.veryHigh === 1 && bp.outOfRange === 1, JSON.stringify(bp));
  const sugar = report.readings.glucose;
  check('blood sugar is split by when it was taken and the low one counted',
    sugar.count === 2 && sugar.low === 1 && sugar.byContext.fasting.average === 95 && sugar.byContext.random.count === 1,
    JSON.stringify(sugar));
  check('weight shows its change over the month', report.readings.weight.change === -2.5, JSON.stringify(report.readings.weight));
  check('a reading from last month stays out', !report.readings.heart_rate, JSON.stringify(report.readings.heart_rate));

  const m = report.medicines;
  check('doses due are counted from the schedule', m.expected === days * 2 && m.taken === taken && m.skipped === skipped
    && m.missed === days * 2 - taken - skipped && m.items[0].name === 'Metformin', JSON.stringify(m));
  check('the rate is taken over due', m.rate === Math.round((taken / (days * 2)) * 100), JSON.stringify(m));

  check('the children\'s vaccines are counted', report.vaccinations.children === 1 && report.vaccinations.overdue > 0,
    JSON.stringify(report.vaccinations));
  const codes = report.highlights.map((h) => h.code);
  check('the highlights put the very high pressure and the low sugar first',
    codes[0] === 'bp_very_high' && codes[1] === 'glucose_low', JSON.stringify(codes));
  check('the highlights flag low adherence, the weight change and overdue vaccines',
    codes.includes('low_adherence') && codes.includes('weight_change') && codes.includes('vaccines_overdue'), JSON.stringify(codes));

  response = await call('POST', '/health-report/summary', { token, body: { month, language: 'en' } });
  check('the demo summary is written from the numbers', response.status === 200 && response.data.ai === false
    && response.data.summary.includes('blood pressure') && response.data.summary.includes(`${taken} of ${days * 2} doses`),
  JSON.stringify(response));

  const other = await register('reportother');
  response = await call('GET', `/health-report?month=${month}`, { token: other });
  check('another person sees an empty report', response.data?.medicines.expected === 0
    && Object.keys(response.data.readings).length === 0, JSON.stringify(response.data));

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
