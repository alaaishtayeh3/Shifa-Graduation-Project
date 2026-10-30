// A pharmacy's own medicine list (GET /pharmacies/:id/medicines), used by its storefront page.
// Run all suites with `npm test` (see backend/README.md). Uses the database from .env and deletes
// everything it creates (users @test.local, "E2E ..." pharmacies and medicines).
const nodePath = require('path');
const ROOT = nodePath.resolve(__dirname, '..');
require('dotenv').config({ path: nodePath.join(ROOT, '.env') });
const pool = require('../src/config/db');
const { palestineNow, addDays } = require('../src/services/time');

async function cleanup() {
  await pool.query("DELETE FROM pharmacies WHERE name LIKE 'E2E Pharmacy%'");
  await pool.query("DELETE FROM medicines WHERE name LIKE 'E2E %'");
  await pool.query("DELETE FROM users WHERE email LIKE '%@test.local'");
  const [[left]] = await pool.query(
    `SELECT (SELECT COUNT(*) FROM users) users, (SELECT COUNT(*) FROM pharmacies) pharmacies,
            (SELECT COUNT(*) FROM medicines) medicines`,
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
  return { status: res.status, data: await res.json() };
}

async function register(name) {
  const email = `${name}${tag}@test.local`;
  const r = await call('POST', '/auth/register', { body: { name, email, password: 'password123' } });
  return { id: r.data.user.id, email };
}
const login = async (email) =>
  (await call('POST', '/auth/login', { body: { email, password: 'password123' } })).data.token;

(async () => {
  const today = palestineNow().date;
  const admin = await register('platadmin');
  await pool.query("UPDATE users SET role = 'platform_admin' WHERE id = ?", [admin.id]);
  const ownerA = await register('ownera');
  const ownerB = await register('ownerb');
  const adminToken = await login(admin.email);
  const makePharmacy = async (name, owner) =>
    (await call('POST', '/platform-admin/pharmacies', { token: adminToken, body: { name, area: 'Test', adminUserId: owner.id } })).data.id;
  const pidA = await makePharmacy('E2E Pharmacy A', ownerA);
  const pidB = await makePharmacy('E2E Pharmacy B', ownerB);
  const tokenA = await login(ownerA.email);
  const tokenB = await login(ownerB.email);

  const newMedicine = async (token, name, generic, extra = {}) =>
    (await call('POST', '/medicines', { token, body: { name, genericName: generic, strength: '500 mg', category: 'Test', ...extra } })).data;
  const stock = (token, medicineId, body) => call('PUT', `/pharmacy-admin/inventory/${medicineId}`, { token, body });

  const sell = await newMedicine(tokenA, 'E2E Sellable', 'Zetamol');
  const off = await newMedicine(tokenA, 'E2E Switched Off', 'Offium');
  const old = await newMedicine(tokenA, 'E2E Expired', 'Oldium');
  const rx = await newMedicine(tokenA, 'E2E Prescription', 'Rxium', { requiresPrescription: true });
  const onlyB = await newMedicine(tokenB, 'E2E Only At B', 'Bium');
  await stock(tokenA, sell.id, { price: 12.5 });
  await stock(tokenA, off.id, { price: 8, available: false });
  await stock(tokenA, old.id, { price: 5, expiryDate: addDays(today, -10) });
  await stock(tokenA, rx.id, { price: 30 });
  await stock(tokenB, onlyB.id, { price: 3 });
  await stock(tokenB, sell.id, { price: 99 }); // same medicine, another pharmacy and price

  let r = await call('GET', `/pharmacies/${pidA}/medicines`);
  const names = r.data.map((m) => m.name);
  check('public: no login needed, lists this pharmacy\'s four medicines', r.status === 200 && r.data.length === 4, r.status + JSON.stringify(names));
  check('another pharmacy\'s medicine is not listed', !names.includes('E2E Only At B'), JSON.stringify(names));

  const sellRow = r.data.find((m) => m.name === 'E2E Sellable');
  check('row has the catalog fields and this pharmacy\'s own price', sellRow && sellRow.id === sell.id && sellRow.genericName === 'Zetamol' && sellRow.strength === '500 mg' && sellRow.price === 12.5 && sellRow.available === true && sellRow.requiresPrescription === false, JSON.stringify(sellRow));
  check('the same medicine shows the other pharmacy\'s price there', (await call('GET', `/pharmacies/${pidB}/medicines`)).data.find((m) => m.id === sell.id).price === 99);
  check('prescription flag is a boolean true', r.data.find((m) => m.name === 'E2E Prescription').requiresPrescription === true);
  check('switched-off medicine -> available false', r.data.find((m) => m.name === 'E2E Switched Off').available === false);
  check('expired medicine -> available false', r.data.find((m) => m.name === 'E2E Expired').available === false);
  const firstTwo = r.data.slice(0, 2).map((m) => m.available);
  check('sellable medicines come first, unavailable ones last', r.data.slice(0, 2).every((m) => m.available) && r.data.slice(2).every((m) => !m.available), JSON.stringify(firstTwo));

  r = await call('GET', `/pharmacies/${pidA}/medicines?search=zeta`);
  check('search matches the generic name', r.data.length === 1 && r.data[0].name === 'E2E Sellable', JSON.stringify(r.data));
  r = await call('GET', `/pharmacies/${pidA}/medicines?search=switched`);
  check('search matches the brand name', r.data.length === 1 && r.data[0].name === 'E2E Switched Off', JSON.stringify(r.data));
  r = await call('GET', `/pharmacies/${pidA}/medicines?search=nothing-like-this`);
  check('no match -> empty list', r.status === 200 && Array.isArray(r.data) && r.data.length === 0, JSON.stringify(r.data));
  r = await call('GET', `/pharmacies/${pidA}/medicines?search=%25%27%20OR%201%3D1%20--`);
  check('a search with SQL characters is just text', r.status === 200 && r.data.length === 0, r.status);

  r = await call('GET', '/pharmacies/99999999/medicines');
  check('unknown pharmacy -> 404', r.status === 404, r.status);
  r = await call('GET', '/pharmacies/abc/medicines');
  check('a non-numeric id -> 404, not a server error', r.status === 404, r.status);

  const [[{ n: emptyShelf }]] = await pool.query(
    `SELECT COUNT(*) n FROM pharmacies p WHERE p.id = ? AND NOT EXISTS (SELECT 1 FROM pharmacy_medicines pm WHERE pm.pharmacy_id = p.id)`,
    [pidA],
  );
  check('(setup) pharmacy A really has stock', emptyShelf === 0);

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((e) => { console.error(e); process.exitCode = 1; })
  .finally(async () => { await cleanup(); await pool.end(); });
