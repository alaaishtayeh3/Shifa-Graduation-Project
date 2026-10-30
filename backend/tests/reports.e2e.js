// Pharmacy and platform reports, with hand-computed numbers and CSV export.
// Run all suites with `npm test` (see backend/README.md). Uses the database from .env and deletes
// everything it creates (users @test.local, "E2E ..." pharmacies and medicines).
const nodePath = require('path');
const ROOT = nodePath.resolve(__dirname, '..');
require('dotenv').config({ path: nodePath.join(ROOT, '.env') });
const fs = require('fs');
const pool = require('../src/config/db');
const { palestineNow, addDays } = require('../src/services/time');

async function cleanup() {
  const [files] = await pool.query(
    "SELECT file_name FROM prescriptions WHERE user_id IN (SELECT id FROM users WHERE email LIKE '%@test.local')",
  );
  for (const { file_name } of files) fs.rmSync(`${ROOT}/uploads/prescriptions/${file_name}`, { force: true });
  await pool.query("DELETE FROM orders WHERE user_id IN (SELECT id FROM users WHERE email LIKE '%@test.local')");
  await pool.query("DELETE FROM pharmacies WHERE name LIKE 'E2E Pharmacy%'");
  await pool.query("DELETE FROM medicines WHERE name LIKE 'E2E %' OR name LIKE '=E2E %'");
  await pool.query("DELETE FROM users WHERE email LIKE '%@test.local'");
  const [[left]] = await pool.query(
    `SELECT (SELECT COUNT(*) FROM users) users, (SELECT COUNT(*) FROM orders) orders,
            (SELECT COUNT(*) FROM ratings) ratings, (SELECT COUNT(*) FROM prescriptions) prescriptions,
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

async function call(method, path, { body, token, form } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  let payload = form;
  if (body) {
    headers['Content-Type'] = 'application/json';
    payload = JSON.stringify(body);
  }
  const res = await fetch(BASE + path, { method, headers, body: payload });
  const type = res.headers.get('content-type') || '';
  const disposition = res.headers.get('content-disposition') || '';
  let data = null;
  let bom = false;
  if (res.status !== 204) {
    if (type.includes('json')) data = await res.json();
    else {
      // res.text() would drop the BOM, so look at the raw bytes first.
      const bytes = Buffer.from(await res.arrayBuffer());
      bom = bytes[0] === 0xef && bytes[1] === 0xbb && bytes[2] === 0xbf;
      data = bytes.toString('utf8').replace(/^﻿/, '');
    }
  }
  return { status: res.status, data, type, disposition, bom };
}

async function register(name) {
  const email = `${name}${tag}@test.local`;
  const r = await call('POST', '/auth/register', { body: { name, email, password: 'password123' } });
  return { id: r.data.user.id, email, token: r.data.token };
}
const login = async (email) =>
  (await call('POST', '/auth/login', { body: { email, password: 'password123' } })).data.token;

(async () => {
  const today = palestineNow().date;

  // Numbers already in the database, so the platform checks compare differences.
  const adminSeed = await register('seedadmin');
  await pool.query("UPDATE users SET role = 'platform_admin' WHERE id = ?", [adminSeed.id]);
  const adminToken = await login(adminSeed.email);
  const base = (await call('GET', '/platform-admin/reports/summary', { token: adminToken })).data;

  const ownerA = await register('ownerA');
  const ownerB = await register('ownerB');
  const pat = await register('patient');
  const T = pat.token;
  const phA = (await call('POST', '/platform-admin/pharmacies', { token: adminToken, body: { name: 'E2E Pharmacy A', area: 'Test', adminUserId: ownerA.id } })).data.id;
  const phB = (await call('POST', '/platform-admin/pharmacies', { token: adminToken, body: { name: 'E2E Pharmacy B', area: 'Test', adminUserId: ownerB.id } })).data.id;
  const tA = await login(ownerA.email);
  const tB = await login(ownerB.email);

  await call('PUT', '/pharmacy-admin/pharmacy', { token: tA, body: { deliveryAvailable: true } });
  await call('PUT', '/pharmacy-admin/delivery-zones', { token: tA, body: [{ area: 'Z', fee: 5 }] });

  const mk = async (token, body) => (await call('POST', '/medicines', { token, body })).data.id;
  const m1 = await mk(tA, { name: 'E2E Alpha', genericName: 'a', strength: '1mg', category: 'x' });
  const m2 = await mk(tA, { name: '=E2E Sum Med', genericName: 'b', strength: '2mg', category: 'x' });
  const m3 = await mk(tA, { name: 'E2E Rx Med', genericName: 'c', strength: '3mg', category: 'x', requiresPrescription: true });
  for (const [t, m, price] of [[tA, m1, 10], [tA, m2, 20], [tA, m3, 30], [tB, m1, 10]]) {
    await call('PUT', `/pharmacy-admin/inventory/${m}`, { token: t, body: { price } });
  }

  const order = async (pharmacyId, items, extra = {}) =>
    (await call('POST', '/orders', { token: T, body: { pharmacyId, fulfillment: 'pickup', items, ...extra } })).data.id;
  const move = (token, id, statuses) => statuses.reduce(
    (p, s) => p.then(() => call('PATCH', `/pharmacy-admin/orders/${id}/status`, { token, body: { status: s } })), Promise.resolve());
  const done = ['confirmed', 'preparing', 'ready', 'completed'];

  const a1 = await order(phA, [{ medicineId: m1, quantity: 3 }, { medicineId: m2, quantity: 1 }]); // 50
  await move(tA, a1, done);
  const a2 = await order(phA, [{ medicineId: m1, quantity: 1 }], { fulfillment: 'delivery', deliveryAddress: 'x', deliveryArea: 'Z' }); // 10 + 5
  await move(tA, a2, ['confirmed', 'preparing', 'out_for_delivery', 'completed']);
  const a3 = await order(phA, [{ medicineId: m2, quantity: 2 }]); // 40, cancelled
  await call('POST', `/orders/${a3}/cancel`, { token: T });
  const a4 = await order(phA, [{ medicineId: m1, quantity: 1 }]); // rejected
  await move(tA, a4, ['rejected']);
  await order(phA, [{ medicineId: m1, quantity: 1 }]); // a5 stays pending
  const pdf = () => { const f = new FormData(); f.append('file', new Blob(['%PDF-1.4'], { type: 'application/pdf' }), 'rx.pdf'); return f; };
  const a6 = await order(phA, [{ medicineId: m3, quantity: 1 }]); // prescription approved
  const rx6 = (await call('POST', `/orders/${a6}/prescription`, { token: T, form: pdf() })).data.prescriptions[0].id;
  await call('POST', `/pharmacy-admin/orders/${a6}/prescriptions/${rx6}/review`, { token: tA, body: { decision: 'approved' } });
  const a7 = await order(phA, [{ medicineId: m3, quantity: 1 }]); // prescription rejected
  const rx7 = (await call('POST', `/orders/${a7}/prescription`, { token: T, form: pdf() })).data.prescriptions[0].id;
  await call('POST', `/pharmacy-admin/orders/${a7}/prescriptions/${rx7}/review`, { token: tA, body: { decision: 'rejected', note: 'unclear' } });
  const b1 = await order(phB, [{ medicineId: m1, quantity: 2 }]); // 20
  await move(tB, b1, done);
  await call('PUT', `/orders/${a1}/rating`, { token: T, body: { stars: 5 } });
  await call('PUT', `/orders/${a2}/rating`, { token: T, body: { stars: 3 } });
  await call('PUT', `/orders/${b1}/rating`, { token: T, body: { stars: 1 } });

  // ================= pharmacy A =================
  let r = await call('GET', '/pharmacy-admin/reports/summary', { token: tA });
  const s = r.data;
  check('pharmacy summary: 200 and default range is 30 days ending today', r.status === 200 && s.range.to === today && s.range.from === addDays(today, -29), JSON.stringify(s.range));
  check('7 orders; by status', s.orders.total === 7 && s.orders.byStatus.completed === 2 && s.orders.byStatus.cancelled === 1 && s.orders.byStatus.rejected === 1 && s.orders.byStatus.pending === 2 && s.orders.byStatus.awaiting_prescription === 1 && s.orders.byStatus.confirmed === 0, JSON.stringify(s.orders));
  check('revenue 65 = items 60 + delivery fees 5 (completed only)', s.revenue === 65 && s.itemsRevenue === 60 && s.deliveryFees === 5, JSON.stringify(s));
  check('average order value 32.5', s.averageOrderValue === 32.5, s.averageOrderValue);
  check('cancellation rate = 2 of 7 = 0.286', s.cancellationRate === 0.286, s.cancellationRate);
  check('completed split: pickup 1 / 50, delivery 1 / 15', s.completedByFulfillment.pickup.orders === 1 && s.completedByFulfillment.pickup.revenue === 50 && s.completedByFulfillment.delivery.orders === 1 && s.completedByFulfillment.delivery.revenue === 15, JSON.stringify(s.completedByFulfillment));
  check('ratings: 2, average 4 (only my pharmacy)', s.ratings.count === 2 && s.ratings.average === 4, JSON.stringify(s.ratings));
  check('prescriptions reviewed: 1 approved, 1 rejected', s.prescriptionsReviewed.approved === 1 && s.prescriptionsReviewed.rejected === 1, JSON.stringify(s.prescriptionsReviewed));
  check('pharmacy summary has no platform section', !('platform' in s));

  r = await call('GET', '/pharmacy-admin/reports/summary', { token: tB });
  check("pharmacy B only sees its own order (1 completed, revenue 20, rating 1)", r.data.orders.total === 1 && r.data.revenue === 20 && r.data.ratings.average === 1, JSON.stringify(r.data));

  r = await call('GET', `/pharmacy-admin/reports/summary?from=${addDays(today, -10)}&to=${addDays(today, -5)}`, { token: tA });
  check('a past range with no orders is all zeros', r.data.orders.total === 0 && r.data.revenue === 0 && r.data.averageOrderValue === 0 && r.data.cancellationRate === 0, JSON.stringify(r.data));
  r = await call('GET', `/pharmacy-admin/reports/summary?from=${today}&to=${today}`, { token: tA });
  check('single-day range (today to today) includes today', r.data.orders.total === 7, JSON.stringify(r.data.orders));

  r = await call('GET', '/pharmacy-admin/reports/sales-by-day', { token: tA });
  const todayRow = r.data.find((d) => d.date === today);
  check('sales-by-day: 30 rows, today = 7 orders / 2 completed / 65', r.data.length === 30 && todayRow.orders === 7 && todayRow.completed === 2 && todayRow.revenue === 65, JSON.stringify(todayRow));
  check('days without orders are zeros, dates ascending', r.data[0].orders === 0 && r.data[0].date === addDays(today, -29) && r.data[29].date === today);
  r = await call('GET', `/pharmacy-admin/reports/sales-by-day?from=${addDays(today, -2)}&to=${today}`, { token: tA });
  check('custom 3-day range -> 3 rows', r.data.length === 3, r.data.length);

  r = await call('GET', '/pharmacy-admin/reports/top-medicines', { token: tA });
  check('top medicines (completed only): Alpha 4 units / 40, then =E2E Sum Med 1 / 20', r.data.length === 2 && r.data[0].name === 'E2E Alpha' && r.data[0].units === 4 && r.data[0].revenue === 40 && r.data[0].orders === 2 && r.data[1].units === 1 && r.data[1].revenue === 20, JSON.stringify(r.data));
  r = await call('GET', '/pharmacy-admin/reports/top-medicines?limit=1', { token: tA });
  check('limit=1 -> one row', r.data.length === 1, r.data.length);
  r = await call('GET', '/pharmacy-admin/reports/top-medicines', { token: tB });
  check('pharmacy B top medicines: Alpha 2 units only', r.data.length === 1 && r.data[0].units === 2, JSON.stringify(r.data));

  // csv
  r = await call('GET', '/pharmacy-admin/reports/top-medicines?format=csv', { token: tA });
  const lines = r.data.split('\r\n');
  check('CSV: text/csv, attachment, BOM, header row', r.status === 200 && r.type.startsWith('text/csv') && /attachment; filename="top-medicines-/.test(r.disposition) && r.bom && lines[0] === 'medicineId,name,strength,units,revenue,orders', r.type + r.disposition + lines[0]);
  check("CSV: a name starting with '=' is neutralised with a leading quote", lines.some((l) => l.includes(",'=E2E Sum Med,")), r.data);
  r = await call('GET', '/pharmacy-admin/reports/sales-by-day?format=csv', { token: tA });
  check('sales CSV has header + 30 rows', r.data.trim().split('\r\n').length === 31, r.data.split('\r\n').length);
  r = await call('GET', '/pharmacy-admin/reports/sales-by-day?format=xml', { token: tA });
  check('unknown format -> 400', r.status === 400, r.status);

  // validation + permissions
  for (const [name, q] of [['from after to', `from=${today}&to=${addDays(today, -1)}`], ['bad date', 'from=2026-02-31'], ['non-date', 'to=yesterday'], ['range over 366 days', `from=${addDays(today, -400)}&to=${today}`]]) {
    r = await call('GET', `/pharmacy-admin/reports/summary?${q}`, { token: tA });
    check(`${name} -> 400`, r.status === 400, r.status);
  }
  r = await call('GET', `/pharmacy-admin/reports/summary?from=${addDays(today, -365)}&to=${today}`, { token: tA });
  check('exactly 366 days is allowed', r.status === 200, r.status);
  for (const q of ['limit=0', 'limit=101', 'limit=abc']) {
    r = await call('GET', `/pharmacy-admin/reports/top-medicines?${q}`, { token: tA });
    check(`${q} -> 400`, r.status === 400, r.status);
  }
  r = await call('GET', '/pharmacy-admin/reports/summary');
  check('reports need a token -> 401', r.status === 401, r.status);
  r = await call('GET', '/pharmacy-admin/reports/summary', { token: T });
  check('patient cannot read pharmacy reports -> 403', r.status === 403, r.status);
  r = await call('GET', '/platform-admin/reports/summary', { token: tA });
  check('pharmacy admin cannot read platform reports -> 403', r.status === 403, r.status);
  r = await call('GET', '/pharmacy-admin/reports/top-pharmacies', { token: tA });
  check('top-pharmacies is not a pharmacy report -> 404', r.status === 404, r.status);

  // ================= platform =================
  r = await call('GET', '/platform-admin/reports/summary', { token: adminToken });
  const p = r.data;
  const d = (a, b) => a - b;
  check('platform: 8 more orders than before, 85 more revenue', d(p.orders.total, base.orders.total) === 8 && d(p.revenue, base.revenue) === 85, `${p.orders.total - base.orders.total} / ${p.revenue - base.revenue}`);
  check('platform: completed +3, cancelled +1, rejected +1', d(p.orders.byStatus.completed, base.orders.byStatus.completed) === 3 && d(p.orders.byStatus.cancelled, base.orders.byStatus.cancelled) === 1 && d(p.orders.byStatus.rejected, base.orders.byStatus.rejected) === 1);
  check('platform: users +3 new (ownerA, ownerB, patient), roles patient +1 / pharmacy_admin +2', d(p.platform.users.new, base.platform.users.new) === 3 && d(p.platform.users.byRole.patient, base.platform.users.byRole.patient) === 1 && d(p.platform.users.byRole.pharmacy_admin, base.platform.users.byRole.pharmacy_admin) === 2, JSON.stringify(p.platform.users));
  check('platform: 2 more pharmacies, both with completed orders', d(p.platform.pharmacies.total, base.platform.pharmacies.total) === 2 && d(p.platform.pharmacies.withCompletedOrders, base.platform.pharmacies.withCompletedOrders) === 2, JSON.stringify(p.platform.pharmacies));
  check('platform: 3 more ratings', d(p.ratings.count, base.ratings.count) === 3);
  check('platform: donations section present with all 4 statuses', ['pending_review', 'under_review', 'preliminarily_accepted', 'rejected'].every((k) => k in p.platform.donations.byStatus), JSON.stringify(p.platform.donations));
  check('platform: prescriptions reviewed +1 / +1', d(p.prescriptionsReviewed.approved, base.prescriptionsReviewed.approved) === 1 && d(p.prescriptionsReviewed.rejected, base.prescriptionsReviewed.rejected) === 1);

  r = await call('GET', '/platform-admin/reports/top-pharmacies?limit=100', { token: adminToken });
  const names = r.data.map((x) => x.name);
  const A = r.data.find((x) => x.name === 'E2E Pharmacy A');
  const B = r.data.find((x) => x.name === 'E2E Pharmacy B');
  check('top pharmacies: A revenue 65 / 2 orders / rating 4, B revenue 20 / 1 / 1', A.revenue === 65 && A.completedOrders === 2 && A.averageRating === 4 && A.ratingCount === 2 && B.revenue === 20 && B.completedOrders === 1 && B.averageRating === 1, JSON.stringify([A, B]));
  check('ranked by revenue (A before B) and includes pharmacies with no sales', names.indexOf('E2E Pharmacy A') < names.indexOf('E2E Pharmacy B') && r.data.some((x) => x.completedOrders === 0), JSON.stringify(names));
  r = await call('GET', '/platform-admin/reports/top-pharmacies?format=csv', { token: adminToken });
  check('top pharmacies CSV', r.status === 200 && r.bom && r.data.split('\r\n')[0] === 'pharmacyId,name,area,completedOrders,revenue,averageRating,ratingCount', r.data.split('\r\n')[0]);
  r = await call('GET', '/platform-admin/reports/sales-by-day', { token: adminToken });
  const pt = r.data.find((x) => x.date === today);
  check('platform sales-by-day today includes all pharmacies', pt.orders - (base ? 0 : 0) >= 8 && pt.revenue >= 85, JSON.stringify(pt));
  r = await call('GET', '/platform-admin/reports/top-medicines', { token: adminToken });
  const alpha = r.data.find((x) => x.name === 'E2E Alpha');
  check('platform top medicines: Alpha 6 units (4 from A + 2 from B), revenue 60', alpha && alpha.units === 6 && alpha.revenue === 60 && alpha.orders === 3, JSON.stringify(alpha));
  r = await call('GET', '/platform-admin/reports/summary', { token: tA });
  check('platform reports still 403 for pharmacy admin', r.status === 403, r.status);

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((e) => { console.error(e); process.exitCode = 1; })
  .finally(async () => { await cleanup(); await pool.end(); });
