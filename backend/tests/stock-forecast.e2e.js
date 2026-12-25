// Running-out estimates for a pharmacy's stock, from recorded quantities and recent orders.
// Run with the other suites on a throwaway database (see tests/run-all.js).
const nodePath = require('path');
const ROOT = nodePath.resolve(__dirname, '..');
require('dotenv').config({ path: nodePath.join(ROOT, '.env') });
const pool = require('../src/config/db');
const { palestineNow, addDays } = require('../src/services/time');
const stock = require('../src/services/stockForecast');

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
  return { status: res.status, data: res.status === 204 ? null : await res.json().catch(() => null) };
}
async function register(name) {
  const email = `${name}${tag}@test.local`;
  const r = await call('POST', '/auth/register', { body: { name, email, password: 'password123' } });
  return { id: r.data.user.id, email, token: r.data.token };
}
const login = async (email) => (await call('POST', '/auth/login', { body: { email, password: 'password123' } })).data.token;

(async () => {
  const today = palestineNow().date;

  // The calculation on its own.
  const rows = stock.forecast([
    { medicineId: 1, name: 'Fast', quantity: 10, sold7: 7, sold30: 15, available: 1 },
    { medicineId: 2, name: 'Empty', quantity: 0, sold7: 0, sold30: 2, available: 1 },
    { medicineId: 3, name: 'NoCount', quantity: null, sold7: 1, sold30: 3, available: 1 },
    { medicineId: 4, name: 'Idle', quantity: 100, sold7: 0, sold30: 0, available: 1 },
    { medicineId: 5, name: 'Plenty', quantity: 50, sold7: 2, sold30: 30, available: 1 },
    { medicineId: 6, name: 'Urgent', quantity: 3, sold7: 7, sold30: 30, available: 1 },
  ], '2026-12-24', addDays);
  check('the most urgent come first', rows.map((r) => r.name).join() === 'Empty,Urgent,Fast,NoCount,Plenty,Idle', rows.map((r) => r.name).join());
  const fast = rows.find((r) => r.name === 'Fast');
  check('the daily rate weighs the last week as much as the month', fast.dailyRate === 0.75 && fast.daysLeft === 13 && fast.level === 'soon'
    && fast.runOutDate === '2027-01-06', JSON.stringify(fast));
  check('a rush in the last week is marked as rising', fast.trend === 'rising' && rows.find((r) => r.name === 'Plenty').trend === 'steady');
  check('the reorder suggestion covers 30 days', fast.suggestedReorder === 13 && rows.find((r) => r.name === 'Plenty').suggestedReorder === 0, JSON.stringify(fast));
  check('no recorded quantity: unknown, without a date', rows.find((r) => r.name === 'NoCount').daysLeft === null && rows.find((r) => r.name === 'NoCount').level === 'unknown');
  check('nothing ordered: no demand', rows.find((r) => r.name === 'Idle').level === 'no_demand');
  check('a week or less: critical', rows.find((r) => r.name === 'Urgent').level === 'critical');

  // Through the API.
  const admin = await register('fcadmin');
  await pool.query("UPDATE users SET role = 'platform_admin' WHERE id = ?", [admin.id]);
  const adminToken = await login(admin.email);
  const owner = await register('fcowner');
  const other = await register('fcother');
  const patient = await register('fcpatient');
  const ph = (await call('POST', '/platform-admin/pharmacies', { token: adminToken, body: { name: `E2E Pharmacy FC ${tag}`, area: 'Test', adminUserId: owner.id } })).data.id;
  const ph2 = (await call('POST', '/platform-admin/pharmacies', { token: adminToken, body: { name: `E2E Pharmacy FC2 ${tag}`, area: 'Test', adminUserId: other.id } })).data.id;
  const t = await login(owner.email);
  const t2 = await login(other.email);
  const mk = async (name) => (await call('POST', '/medicines', { token: t, body: { name, genericName: name, strength: '1mg', category: 'x' } })).data.id;
  const hot = await mk(`E2E Hot ${tag}`);
  const cold = await mk(`E2E Cold ${tag}`);
  // Plenty while orders come in (an order cannot ask for more than the stock), then 4 left.
  await call('PUT', `/pharmacy-admin/inventory/${hot}`, { token: t, body: { price: 5, quantity: 100 } });
  await call('PUT', `/pharmacy-admin/inventory/${cold}`, { token: t, body: { price: 5, quantity: 40 } });
  await call('PUT', `/pharmacy-admin/inventory/${hot}`, { token: t2, body: { price: 5, quantity: 100 } });

  const order = async (pharmacyId, quantity) =>
    (await call('POST', '/orders', { token: patient.token, body: { pharmacyId, fulfillment: 'pickup', items: [{ medicineId: hot, quantity }] } })).data;
  const o1 = await order(ph, 4);
  const o2 = await order(ph, 3);
  const o3 = await order(ph, 5); // cancelled below: does not count
  const o4 = await order(ph2, 9); // another pharmacy: does not count
  check('setup: orders placed', [o1, o2, o3, o4].every((o) => o && o.id), JSON.stringify(o1));
  await call('POST', `/orders/${o3.id}/cancel`, { token: patient.token });
  // An order from 20 days ago counts for the month but not the week.
  const o5 = await order(ph, 8);
  await pool.query('UPDATE orders SET created_at = ? WHERE id = ?', [`${addDays(today, -20)} 10:00:00`, o5.id]);
  // And one from 40 days ago does not count at all.
  const o6 = await order(ph, 50);
  await pool.query('UPDATE orders SET created_at = ? WHERE id = ?', [`${addDays(today, -40)} 10:00:00`, o6.id]);
  check('setup: older orders placed', o5 && o5.id && o6 && o6.id, JSON.stringify(o6));
  await call('PUT', `/pharmacy-admin/inventory/${hot}`, { token: t, body: { price: 5, quantity: 4 } });

  let r = await call('GET', '/pharmacy-admin/inventory/forecast', { token: patient.token });
  check('a patient cannot see the forecast', r.status === 403, r.status);
  r = await call('GET', '/pharmacy-admin/inventory/forecast', { token: t });
  check('the forecast answers', r.status === 200 && r.data.windowDays === 30 && r.data.recentDays === 7, JSON.stringify(r.data));
  const h = r.data.items.find((i) => i.medicineId === hot);
  const c = r.data.items.find((i) => i.medicineId === cold);
  check('orders of the last week and month are counted, not cancelled, older or other pharmacies\'',
    h.sold7 === 7 && h.sold30 === 15 && h.dailyRate === 0.75, JSON.stringify(h));
  check('the hot medicine runs out within a week', h.level === 'critical' && h.daysLeft === 5 && h.runOutDate === addDays(today, 5)
    && h.suggestedReorder === 19, JSON.stringify(h));
  check('the medicine nobody ordered shows no demand', c.level === 'no_demand' && c.daysLeft === null, JSON.stringify(c));
  check('the summary counts the urgent ones', r.data.summary.critical >= 1 && r.data.items[0].medicineId === hot, JSON.stringify(r.data.summary));

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((err) => {
    console.error(err);
    process.exitCode = 1;
  })
  .finally(async () => {
    await pool.query("DELETE FROM orders WHERE user_id IN (SELECT id FROM users WHERE email LIKE ?)", [`%${tag}@test.local`]);
    await pool.query('DELETE FROM pharmacies WHERE name LIKE ?', [`E2E Pharmacy FC% ${tag}`]);
    await pool.query('DELETE FROM medicines WHERE name LIKE ?', [`E2E % ${tag}`]);
    await pool.query('DELETE FROM users WHERE email LIKE ?', [`%${tag}@test.local`]);
    await pool.end();
  });
