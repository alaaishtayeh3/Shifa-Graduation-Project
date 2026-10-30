// Medication reminders, patient alerts, stock and expiry tracking, pharmacy alerts.
// Run all suites with `npm test` (see backend/README.md). Uses the database from .env and deletes
// everything it creates (users @test.local, "E2E ..." pharmacies and medicines).
const nodePath = require('path');
const ROOT = nodePath.resolve(__dirname, '..');
require('dotenv').config({ path: nodePath.join(ROOT, '.env') });
const pool = require('../src/config/db');
const { palestineNow, addDays } = require('../src/services/time');

async function cleanup() {
  await pool.query("DELETE FROM orders WHERE user_id IN (SELECT id FROM users WHERE email LIKE '%@test.local')");
  await pool.query("DELETE FROM pharmacies WHERE name LIKE 'E2E Pharmacy%'");
  await pool.query("DELETE FROM medicines WHERE name LIKE 'E2E %'");
  await pool.query("DELETE FROM users WHERE email LIKE '%@test.local'");
  const [[left]] = await pool.query(
    `SELECT (SELECT COUNT(*) FROM users) users, (SELECT COUNT(*) FROM orders) orders,
            (SELECT COUNT(*) FROM medication_schedules) schedules, (SELECT COUNT(*) FROM dose_logs) dose_logs,
            (SELECT COUNT(*) FROM pharmacies) pharmacies, (SELECT COUNT(*) FROM medicines) medicines`,
  );
  console.log('after cleanup:', JSON.stringify(left));
}

const BASE = process.env.TEST_API_URL || 'http://localhost:3000/api';
const tag = Math.floor(Math.random() * 1e9);
let failures = 0;
let total = 0;

function check(name, ok, extra = '') {
  total++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${ok ? '' : '  -> ' + extra}`);
  if (!ok) failures++;
}

async function call(method, path, { body, token } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body) headers['Content-Type'] = 'application/json';
  const res = await fetch(BASE + path, { method, headers, body: body ? JSON.stringify(body) : undefined });
  const data = res.status === 204 ? null : await res.json();
  return { status: res.status, data };
}

async function register(name) {
  const email = `${name}${tag}@test.local`;
  const r = await call('POST', '/auth/register', { body: { name, email, password: 'password123' } });
  return { id: r.data.user.id, email, token: r.data.token };
}
const login = async (email) =>
  (await call('POST', '/auth/login', { body: { email, password: 'password123' } })).data.token;

(async () => {
  const now = palestineNow();
  const today = now.date;
  const yesterday = addDays(today, -1);
  const tomorrow = addDays(today, 1);
  const inTen = addDays(today, 10);

  const admin = await register('platadmin');
  await pool.query("UPDATE users SET role = 'platform_admin' WHERE id = ?", [admin.id]);
  const owner = await register('owner');
  const pat = await register('patient');
  const other = await register('other');
  const adminToken = await login(admin.email);
  const ph = await call('POST', '/platform-admin/pharmacies', { token: adminToken, body: { name: 'E2E Pharmacy', area: 'Test', adminUserId: owner.id } });
  const ownerToken = await login(owner.email);
  const pid = ph.data.id;
  const T = pat.token;

  // ================= patient reminders =================
  let r = await call('GET', '/reminders');
  check('reminders need a token -> 401', r.status === 401, r.status);
  r = await call('POST', '/reminders', { token: T, body: { medicineName: 'X' } });
  check('no times -> 400', r.status === 400, r.status);
  r = await call('POST', '/reminders', { token: T, body: { medicineName: 'X', times: ['8:00'] } });
  check('bad time format -> 400', r.status === 400, r.status);
  r = await call('POST', '/reminders', { token: T, body: { medicineName: 'X', times: ['08:00', '08:00'] } });
  check('duplicate times -> 400', r.status === 400, r.status);
  r = await call('POST', '/reminders', { token: T, body: { medicineName: 'X', times: ['08:00'], startDate: today, endDate: yesterday } });
  check('end before start -> 400', r.status === 400, r.status);
  r = await call('POST', '/reminders', { token: T, body: { times: ['08:00'] } });
  check('neither medicineId nor medicineName -> 400', r.status === 400, r.status);
  r = await call('POST', '/reminders', { token: T, body: { medicineId: 999999, times: ['08:00'] } });
  check('unknown medicineId -> 404', r.status === 404, r.status);
  r = await call('POST', '/reminders', { token: T, body: { medicineName: 'X', times: ['08:00'], startDate: '2026-02-31' } });
  check('impossible date -> 400', r.status === 400, r.status);

  const med = (await call('POST', '/medicines', { token: ownerToken, body: { name: 'E2E Reminder Med', genericName: 'Remindium', strength: '5mg', category: 'x' } })).data;
  r = await call('POST', '/reminders', { token: T, body: { medicineId: med.id, dosage: '1 tablet', times: ['20:00', '08:00'], dosesRemaining: 5 } });
  check('reminder created from catalog medicine, times sorted, starts today', r.status === 201 && r.data.medicineName === 'E2E Reminder Med' && r.data.times.join() === '08:00,20:00' && r.data.startDate === today && r.data.dosesRemaining === 5 && r.data.active === true, JSON.stringify(r.data));
  const rem = r.data;

  r = await call('POST', '/reminders', { token: T, body: { medicineName: 'Custom herbal tea', times: ['09:00'] } });
  check('custom medicine name (not in catalog) works', r.status === 201 && r.data.medicineId === null, JSON.stringify(r.data));
  const custom = r.data;

  r = await call('GET', `/reminders/${rem.id}`, { token: other.token });
  check("other user cannot read my reminder -> 404", r.status === 404, r.status);
  r = await call('GET', '/reminders', { token: other.token });
  check('other user sees none', r.status === 200 && r.data.length === 0, JSON.stringify(r.data));
  r = await call('GET', '/reminders', { token: T });
  check('I see my 2 reminders', r.status === 200 && r.data.length === 2, JSON.stringify(r.data));

  r = await call('GET', '/reminders/today', { token: T });
  check("today lists 3 pending doses (2 + 1), sorted by time", r.status === 200 && r.data.date === today && r.data.doses.length === 3 && r.data.doses.map((d) => d.time).join() === '08:00,09:00,20:00' && r.data.doses.every((d) => d.status === 'pending'), JSON.stringify(r.data));
  r = await call('GET', '/reminders/today?date=bad', { token: T });
  check('today with bad date -> 400', r.status === 400, r.status);
  r = await call('GET', `/reminders/today?date=${yesterday}`, { token: T });
  check('yesterday (before start) has no doses', r.status === 200 && r.data.doses.length === 0, JSON.stringify(r.data));

  // logging doses
  const dose = (id, body, token = T) => call('POST', `/reminders/${id}/doses`, { token, body });
  r = await dose(rem.id, { time: '08:00', status: 'maybe' });
  check("invalid status -> 400", r.status === 400, r.status);
  r = await dose(rem.id, { time: '13:00', status: 'taken' });
  check('time not in schedule -> 400', r.status === 400, r.status);
  r = await dose(rem.id, { time: '08:00', status: 'taken', date: tomorrow });
  check('future date -> 400', r.status === 400, r.status);
  r = await dose(rem.id, { time: '08:00', status: 'taken', date: yesterday });
  check('date before the reminder started -> 400', r.status === 400, r.status);
  r = await dose(rem.id, { time: '08:00', status: 'taken' }, other.token);
  check("cannot log doses on someone else's reminder -> 404", r.status === 404, r.status);
  r = await dose(rem.id, { time: '08:00', status: 'taken' });
  check('taken uses up one dose (5 -> 4)', r.status === 200 && r.data.reminder.dosesRemaining === 4, JSON.stringify(r.data));
  r = await dose(rem.id, { time: '08:00', status: 'taken' });
  check('logging taken twice does not use up another', r.data.reminder.dosesRemaining === 4, JSON.stringify(r.data));
  r = await dose(rem.id, { time: '08:00', status: 'skipped' });
  check('changing taken -> skipped gives the dose back (5)', r.data.reminder.dosesRemaining === 5, JSON.stringify(r.data));
  r = await dose(rem.id, { time: '20:00', status: 'skipped' });
  check('skipping a fresh dose does not change supply', r.data.reminder.dosesRemaining === 5, JSON.stringify(r.data));
  r = await dose(rem.id, { time: '08:00', status: 'taken' });
  check('taken again (4)', r.data.reminder.dosesRemaining === 4, JSON.stringify(r.data));
  r = await call('GET', '/reminders/today', { token: T });
  const byTime = Object.fromEntries(r.data.doses.map((d) => [d.time + ':' + d.scheduleId, d.status]));
  check('today shows taken / skipped / pending', byTime[`08:00:${rem.id}`] === 'taken' && byTime[`20:00:${rem.id}`] === 'skipped' && byTime[`09:00:${custom.id}`] === 'pending', JSON.stringify(byTime));

  // updating
  r = await call('PUT', `/reminders/${rem.id}`, { token: T, body: {} });
  check('empty update -> 400', r.status === 400, r.status);
  r = await call('PUT', `/reminders/${rem.id}`, { token: T, body: { endDate: yesterday } });
  check('update making end before start -> 400', r.status === 400, r.status);
  r = await call('PUT', `/reminders/${rem.id}`, { token: T, body: { dosage: '2 tablets', times: ['07:30', '13:00', '21:00'] } });
  check('update dosage and times', r.status === 200 && r.data.dosage === '2 tablets' && r.data.times.join() === '07:30,13:00,21:00', JSON.stringify(r.data));
  r = await call('PUT', `/reminders/${rem.id}`, { token: T, body: { active: false } });
  check('can pause a reminder', r.status === 200 && r.data.active === false, JSON.stringify(r.data));
  r = await call('GET', '/reminders/today', { token: T });
  check('paused reminder is not in today', r.data.doses.every((d) => d.scheduleId !== rem.id), JSON.stringify(r.data));
  r = await call('GET', '/reminders?active=true', { token: T });
  check('active=true filter hides it', r.data.length === 1 && r.data[0].id === custom.id, JSON.stringify(r.data));
  await call('PUT', `/reminders/${rem.id}`, { token: T, body: { active: true } });

  // ================= patient alerts =================
  r = await call('GET', '/alerts');
  check('alerts need a token -> 401', r.status === 401, r.status);
  // clean slate of reminders, then build one of each alert
  for (const x of (await call('GET', '/reminders', { token: T })).data) await call('DELETE', `/reminders/${x.id}`, { token: T });
  r = await call('DELETE', `/reminders/${rem.id}`, { token: T });
  check('deleting twice -> 404', r.status === 404, r.status);
  r = await call('GET', '/alerts', { token: T });
  check('no reminders -> no alerts', r.status === 200 && r.data.length === 0, JSON.stringify(r.data));

  await call('POST', '/reminders', { token: T, body: { medicineName: 'Low one', times: ['23:59', '23:58'], dosesRemaining: 4 } });
  await call('POST', '/reminders', { token: T, body: { medicineName: 'Empty one', times: ['23:59'], dosesRemaining: 0 } });
  await call('POST', '/reminders', { token: T, body: { medicineName: 'Plenty', times: ['23:59'], dosesRemaining: 50 } });
  await call('POST', '/reminders', { token: T, body: { medicineName: 'Ends tomorrow', times: ['23:59'], endDate: tomorrow } });
  await call('POST', '/reminders', { token: T, body: { medicineName: 'Ends far away', times: ['23:59'], endDate: addDays(today, 30) } });
  await call('POST', '/reminders', { token: T, body: { medicineName: 'Missed one', times: ['00:00'] } });
  r = await call('GET', '/alerts', { token: T });
  const a = r.data;
  const find = (type, name) => a.find((x) => x.type === type && x.medicineName === name);
  check('low_supply with 2 days left (4 doses, 2/day)', find('low_supply', 'Low one')?.daysLeft === 2 && find('low_supply', 'Low one').severity === 'warning', JSON.stringify(a));
  check('out_of_supply is urgent', find('out_of_supply', 'Empty one')?.severity === 'urgent', JSON.stringify(a));
  check('plenty of supply -> no alert', !a.some((x) => x.medicineName === 'Plenty'), JSON.stringify(a));
  check('course_ending with 1 day left', find('course_ending', 'Ends tomorrow')?.daysLeft === 1, JSON.stringify(a));
  check('course ending in 30 days -> no alert', !a.some((x) => x.medicineName === 'Ends far away'), JSON.stringify(a));
  check('missed_dose for the 00:00 dose', find('missed_dose', 'Missed one')?.time === '00:00', JSON.stringify(a));
  check('alerts sorted: urgent first', a[0].severity === 'urgent' && a.findIndex((x) => x.severity === 'info') > a.findIndex((x) => x.severity === 'warning'), JSON.stringify(a.map((x) => x.severity)));
  const missed = find('missed_dose', 'Missed one');
  await call('POST', `/reminders/${missed.scheduleId}/doses`, { token: T, body: { time: '00:00', status: 'taken' } });
  r = await call('GET', '/alerts', { token: T });
  check('logging the dose clears the missed_dose alert', !r.data.some((x) => x.type === 'missed_dose'), JSON.stringify(r.data));
  r = await call('GET', '/alerts', { token: other.token });
  check("other user's alerts are empty", r.data.length === 0, JSON.stringify(r.data));

  // ================= pharmacy stock + alerts =================
  const stock = (medId, body) => call('PUT', `/pharmacy-admin/inventory/${medId}`, { token: ownerToken, body });
  const m1 = (await call('POST', '/medicines', { token: ownerToken, body: { name: 'E2E Stock Med', genericName: 'Stockium', strength: '1', category: 'x' } })).data;
  const m2 = (await call('POST', '/medicines', { token: ownerToken, body: { name: 'E2E Untracked Med', genericName: 'Untrackium', strength: '1', category: 'x' } })).data;

  r = await stock(m1.id, { price: 10, quantity: -1 });
  check('negative quantity -> 400', r.status === 400, r.status);
  r = await stock(m1.id, { price: 10, quantity: 1.5 });
  check('fractional quantity -> 400', r.status === 400, r.status);
  r = await stock(m1.id, { price: 10, expiryDate: '31-01-2027' });
  check('bad expiry date -> 400', r.status === 400, r.status);
  r = await stock(m1.id, { price: 10, quantity: 3, lowStockThreshold: 5, expiryDate: inTen });
  check('stock saved with quantity, threshold, expiry', r.status === 200 && r.data.quantity === 3 && r.data.lowStockThreshold === 5 && r.data.expiryDate === inTen && r.data.available === true, JSON.stringify(r.data));
  r = await stock(m1.id, { price: 12 });
  check('leaving quantity out keeps it (3), price updated', r.data.quantity === 3 && r.data.expiryDate === inTen && r.data.price === 12, JSON.stringify(r.data));
  await stock(m2.id, { price: 7 });
  r = await call('GET', '/pharmacy-admin/inventory', { token: ownerToken });
  const inv = r.data.find((x) => x.medicineId === m1.id);
  check('inventory lists quantity and expiry', inv.quantity === 3 && inv.expiryDate === inTen && r.data.find((x) => x.medicineId === m2.id).quantity === null, JSON.stringify(r.data));

  r = await call('GET', '/pharmacy-admin/alerts', { token: pat.token });
  check('patient cannot read pharmacy alerts -> 403', r.status === 403, r.status);
  r = await call('GET', '/pharmacy-admin/alerts?days=abc', { token: ownerToken });
  check('bad days -> 400', r.status === 400, r.status);
  r = await call('GET', '/pharmacy-admin/alerts', { token: ownerToken });
  const types = r.data.alerts.filter((x) => x.medicineId === m1.id).map((x) => x.type).sort();
  check('low_stock + expiring_soon (10 days) reported', types.join() === 'expiring_soon,low_stock' && r.data.alerts.find((x) => x.type === 'expiring_soon').daysLeft === 10, JSON.stringify(r.data.alerts));
  check('untracked medicine produces no alert', !r.data.alerts.some((x) => x.medicineId === m2.id), JSON.stringify(r.data.alerts));
  r = await call('GET', '/pharmacy-admin/alerts?days=5', { token: ownerToken });
  check('days=5 no longer warns about expiry in 10 days', !r.data.alerts.some((x) => x.type === 'expiring_soon'), JSON.stringify(r.data.alerts));

  // orders and stock
  const order = (qty, medId = m1.id) => call('POST', '/orders', { token: T, body: { pharmacyId: pid, fulfillment: 'pickup', items: [{ medicineId: medId, quantity: qty }] } });
  const status = (id, s) => call('PATCH', `/pharmacy-admin/orders/${id}/status`, { token: ownerToken, body: { status: s } });
  const qty = async () => (await call('GET', '/pharmacy-admin/inventory', { token: ownerToken })).data.find((x) => x.medicineId === m1.id);

  r = await order(4);
  check('ordering more than the stock -> 400 "Only 3"', r.status === 400 && /Only 3/.test(r.data.error), JSON.stringify(r.data));
  r = await order(5, m2.id);
  check('untracked medicine: any quantity is fine', r.status === 201, JSON.stringify(r.data));

  const o1 = (await order(2)).data;
  check('ordering does not take stock yet', (await qty()).quantity === 3);
  r = await call('GET', '/pharmacy-admin/alerts', { token: ownerToken });
  check('alerts summary counts pending orders (2)', r.data.summary.pendingOrders === 2, JSON.stringify(r.data.summary));
  r = await status(o1.id, 'confirmed');
  check('confirming takes stock (3 -> 1)', r.status === 200 && (await qty()).quantity === 1);
  const o2 = (await order(1)).data;
  r = await status(o1.id, 'rejected');
  check('rejecting a confirmed order gives stock back (3)', r.status === 200 && (await qty()).quantity === 3);
  r = await status(o1.id, 'rejected');
  check('cannot reject twice (409)', r.status === 409, r.status);
  check('rejecting does not return stock twice', (await qty()).quantity === 3);

  const o3 = (await order(3)).data;
  r = await status(o3.id, 'confirmed');
  const afterAll = await qty();
  check('taking the last units sets quantity 0 and unavailable', r.status === 200 && afterAll.quantity === 0 && afterAll.available === false, JSON.stringify(afterAll));
  r = await status(o2.id, 'confirmed');
  check('second order cannot be confirmed without stock -> 409', r.status === 409 && /Only 0/.test(r.data.error), JSON.stringify(r.data));
  r = await order(1);
  check('cannot order an unavailable medicine -> 400', r.status === 400, JSON.stringify(r.data));
  r = await call('GET', `/medicines/${m1.id}/offers`);
  check('public offers show it as unavailable', r.data[0].available === false, JSON.stringify(r.data));
  r = await call('GET', '/pharmacy-admin/alerts', { token: ownerToken });
  check('out_of_stock is urgent and listed first', r.data.alerts[0].type === 'out_of_stock' && r.data.alerts[0].severity === 'urgent', JSON.stringify(r.data.alerts));
  r = await status(o3.id, 'rejected');
  const restocked = await qty();
  check('rejecting returns stock and makes it available again', r.status === 200 && restocked.quantity === 3 && restocked.available === true, JSON.stringify(restocked));

  r = await stock(m1.id, { price: 12, quantity: 3, expiryDate: yesterday });
  r = await call('GET', '/pharmacy-admin/alerts', { token: ownerToken });
  check('expired medicine -> expired alert (urgent, -1 day)', r.data.alerts.some((x) => x.type === 'expired' && x.severity === 'urgent' && x.daysLeft === -1), JSON.stringify(r.data.alerts));
  r = await call('GET', `/medicines/${m1.id}/offers`);
  check('expired medicine shows as unavailable publicly', r.data[0].available === false, JSON.stringify(r.data));
  r = await order(1);
  check('cannot order an expired medicine -> 400', r.status === 400, JSON.stringify(r.data));
  r = await stock(m1.id, { price: 12, quantity: 0 });
  check('quantity 0 forces available=false even if requested true', r.data.available === false, JSON.stringify(r.data));
  r = await stock(m1.id, { price: 12, quantity: null, expiryDate: null });
  check('quantity and expiry can be cleared with null', r.data.quantity === null && r.data.expiryDate === null && r.data.available === true, JSON.stringify(r.data));

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((e) => { console.error(e); process.exitCode = 1; })
  .finally(async () => { await cleanup(); await pool.end(); });
