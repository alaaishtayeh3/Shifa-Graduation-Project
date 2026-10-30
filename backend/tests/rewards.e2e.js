// Reward points, plus two small additions the app needs: pharmacyId in medicine offers
// and the platform admin's pharmacy list.
// Run all suites with `npm test` (see backend/README.md). Uses the database from .env and deletes
// everything it creates (users @test.local, "E2E ..." pharmacies and medicines).
const nodePath = require('path');
const ROOT = nodePath.resolve(__dirname, '..');
require('dotenv').config({ path: nodePath.join(ROOT, '.env') });
const pool = require('../src/config/db');
const { addDays, palestineNow } = require('../src/services/time');

async function cleanup() {
  await pool.query("DELETE FROM orders WHERE user_id IN (SELECT id FROM users WHERE email LIKE '%@test.local')");
  await pool.query("DELETE FROM pharmacies WHERE name LIKE 'E2E Pharmacy%'");
  await pool.query("DELETE FROM medicines WHERE name LIKE 'E2E %'");
  await pool.query("DELETE FROM users WHERE email LIKE '%@test.local'");
  const [[left]] = await pool.query(
    `SELECT (SELECT COUNT(*) FROM users) users, (SELECT COUNT(*) FROM reward_points) reward_points,
            (SELECT COUNT(*) FROM donations) donations, (SELECT COUNT(*) FROM orders) orders`,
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
  return { status: res.status, data: res.status === 204 ? null : await res.json() };
}
async function register(name) {
  const email = `${name}${tag}@test.local`;
  const r = await call('POST', '/auth/register', { body: { name, email, password: 'password123' } });
  return { id: r.data.user.id, email, token: r.data.token };
}
const login = async (email) =>
  (await call('POST', '/auth/login', { body: { email, password: 'password123' } })).data.token;

(async () => {
  const admin = await register('platadmin');
  await pool.query("UPDATE users SET role = 'platform_admin' WHERE id = ?", [admin.id]);
  const adminToken = await login(admin.email);
  const owner = await register('owner');
  const pat = await register('patient');
  const other = await register('other');
  const T = pat.token;

  const ph = await call('POST', '/platform-admin/pharmacies', { token: adminToken, body: { name: 'E2E Pharmacy', area: 'Test', adminUserId: owner.id } });
  const pid = ph.data.id;
  const ownerToken = await login(owner.email);
  const med = (await call('POST', '/medicines', { token: ownerToken, body: { name: 'E2E Reward Med', genericName: 'Rewardium', strength: '1', category: 'x' } })).data;
  await call('PUT', `/pharmacy-admin/inventory/${med.id}`, { token: ownerToken, body: { price: 10 } });

  // ---- additions the app needs
  let r = await call('GET', `/medicines/${med.id}/offers`);
  check('offers include pharmacyId', r.status === 200 && r.data[0].pharmacyId === pid, JSON.stringify(r.data));
  r = await call('GET', '/platform-admin/pharmacies', { token: adminToken });
  const listed = r.data.find((p) => p.id === pid);
  check('platform admin lists pharmacies with their admin', r.status === 200 && listed.adminUserId === owner.id && listed.adminName === 'owner' && listed.adminEmail === owner.email, JSON.stringify(listed));
  check('pharmacies without an admin are listed too', r.data.some((p) => p.adminUserId === null));
  r = await call('GET', '/platform-admin/pharmacies', { token: ownerToken });
  check('pharmacy list is platform-admin only -> 403', r.status === 403, r.status);

  // ---- rewards
  r = await call('GET', '/rewards');
  check('rewards need a token -> 401', r.status === 401, r.status);
  r = await call('GET', '/rewards', { token: T });
  check('a new user has 0 points, the rules are listed', r.status === 200 && r.data.balance === 0 && r.data.history.length === 0 && r.data.rules.some((x) => x.reason === 'order_completed' && x.points === 10) && r.data.rules.some((x) => x.reason === 'donation_accepted' && x.points === 50), JSON.stringify(r.data));

  const order = async () => (await call('POST', '/orders', { token: T, body: { pharmacyId: pid, fulfillment: 'pickup', items: [{ medicineId: med.id, quantity: 1 }] } })).data.id;
  const move = (id, status) => call('PATCH', `/pharmacy-admin/orders/${id}/status`, { token: ownerToken, body: { status } });
  const o1 = await order();
  for (const s of ['confirmed', 'preparing', 'ready']) await move(o1, s);
  r = await call('GET', '/rewards', { token: T });
  check('no points before the order is completed', r.data.balance === 0, r.data.balance);
  await move(o1, 'completed');
  r = await call('GET', '/rewards', { token: T });
  check('completed order -> +10 points, in the history', r.data.balance === 10 && r.data.history[0].reason === 'order_completed' && r.data.history[0].points === 10 && r.data.history[0].refId === o1, JSON.stringify(r.data));

  const o2 = await order();
  await move(o2, 'rejected');
  r = await call('GET', '/rewards', { token: T });
  check('a rejected order earns nothing', r.data.balance === 10, r.data.balance);
  const o3 = await order();
  await call('POST', `/orders/${o3}/cancel`, { token: T });
  r = await call('GET', '/rewards', { token: T });
  check('a cancelled order earns nothing', r.data.balance === 10, r.data.balance);

  const o4 = await order();
  for (const s of ['confirmed', 'preparing', 'ready', 'completed']) await move(o4, s);
  r = await call('GET', '/rewards', { token: T });
  check('a second completed order -> 20 points, 2 history rows', r.data.balance === 20 && r.data.history.length === 2, JSON.stringify(r.data));
  await move(o4, 'completed');
  r = await call('GET', '/rewards', { token: T });
  check('repeating the completed step cannot give points twice', r.data.balance === 20, r.data.balance);

  // donation accepted
  const donation = (await call('POST', '/donations', { token: T, body: { medicineName: 'X', strength: '1', form: 'أقراص', quantity: '1', expiryDate: addDays(palestineNow().date, 100), approximateArea: 'Test' } })).data;
  const review = (status, note) => call('PATCH', `/donation-review/${donation.id}`, { token: ownerToken, body: { status, note } });
  await review('under_review');
  r = await call('GET', '/rewards', { token: T });
  check('a donation under review earns nothing yet', r.data.balance === 20, r.data.balance);
  await review('preliminarily_accepted');
  r = await call('GET', '/rewards', { token: T });
  check('accepted donation -> +50 points (70)', r.data.balance === 70 && r.data.history[0].reason === 'donation_accepted' && r.data.history[0].points === 50, JSON.stringify(r.data));
  const rejected = (await call('POST', '/donations', { token: T, body: { medicineName: 'Y', strength: '1', form: 'أقراص', quantity: '1', expiryDate: addDays(palestineNow().date, 100), approximateArea: 'Test' } })).data;
  await call('PATCH', `/donation-review/${rejected.id}`, { token: ownerToken, body: { status: 'rejected', note: 'no' } });
  r = await call('GET', '/rewards', { token: T });
  check('a rejected donation earns nothing', r.data.balance === 70, r.data.balance);

  r = await call('GET', '/rewards', { token: other.token });
  check("another user's balance is unaffected (0)", r.data.balance === 0 && r.data.history.length === 0, JSON.stringify(r.data));

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((e) => { console.error(e); process.exitCode = 1; })
  .finally(async () => { await cleanup(); await pool.end(); });
