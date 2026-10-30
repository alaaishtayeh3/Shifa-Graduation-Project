// Orders, prescriptions, pharmacy profile/hours/delivery zones, delivery fees.
// Run all suites with `npm test` (see backend/README.md). Uses the database from .env and deletes
// everything it creates (users @test.local, "E2E ..." pharmacies and medicines).
const nodePath = require('path');
const ROOT = nodePath.resolve(__dirname, '..');
require('dotenv').config({ path: nodePath.join(ROOT, '.env') });
const fs = require('fs');
const pool = require('../src/config/db');

async function cleanup() {
  const [files] = await pool.query(
    "SELECT file_name FROM prescriptions WHERE user_id IN (SELECT id FROM users WHERE email LIKE '%@test.local')",
  );
  for (const { file_name } of files) {
    fs.rmSync(`${ROOT}/uploads/prescriptions/${file_name}`, { force: true });
  }
  await pool.query("DELETE FROM orders WHERE user_id IN (SELECT id FROM users WHERE email LIKE '%@test.local')");
  await pool.query("DELETE FROM pharmacies WHERE name LIKE 'E2E Pharmacy%'");
  await pool.query("DELETE FROM medicines WHERE name LIKE 'E2E %'");
  await pool.query("DELETE FROM users WHERE email LIKE '%@test.local'");
  const [[left]] = await pool.query(
    'SELECT (SELECT COUNT(*) FROM users) users, (SELECT COUNT(*) FROM orders) orders, (SELECT COUNT(*) FROM prescriptions) prescriptions, (SELECT COUNT(*) FROM pharmacies) pharmacies, (SELECT COUNT(*) FROM medicines) medicines',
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
  let payload;
  if (form) payload = form;
  else if (body) {
    headers['Content-Type'] = 'application/json';
    payload = JSON.stringify(body);
  }
  const res = await fetch(BASE + path, { method, headers, body: payload });
  const type = res.headers.get('content-type') || '';
  const data = type.includes('json') ? await res.json() : Buffer.from(await res.arrayBuffer());
  return { status: res.status, data, type };
}

async function register(name) {
  const email = `${name}${tag}@test.local`;
  const r = await call('POST', '/auth/register', { body: { name, email, password: 'password123' } });
  return { id: r.data.user.id, email, token: r.data.token };
}
async function login(email) {
  return (await call('POST', '/auth/login', { body: { email, password: 'password123' } })).data.token;
}

(async () => {
  const admin = await register('platadmin');
  await pool.query("UPDATE users SET role = 'platform_admin' WHERE id = ?", [admin.id]);
  const owner = await register('owner');
  const patient = await register('patient');
  const other = await register('otherpatient');
  const outsider = await register('outsider');
  console.log(JSON.stringify({ admin: admin.email, owner: owner.id, outsider: outsider.id }));

  // The harness promotes `platadmin` via create-admin before this runs.
  const adminToken = await login(admin.email);

  // Pharmacy + medicines
  const ph = await call('POST', '/platform-admin/pharmacies', {
    token: adminToken, body: { name: 'E2E Pharmacy', area: 'Test', adminUserId: owner.id },
  });
  const ph2 = await call('POST', '/platform-admin/pharmacies', {
    token: adminToken, body: { name: 'E2E Pharmacy Two', area: 'Test', adminUserId: outsider.id },
  });
  const ownerToken = await login(owner.email);
  const outsiderToken = await login(outsider.email);
  const plain = (await call('POST', '/medicines', { token: ownerToken, body: { name: 'E2E Plain', genericName: 'Plainium', strength: '1', category: 'x' } })).data;
  const rx = (await call('POST', '/medicines', { token: ownerToken, body: { name: 'E2E Rx', genericName: 'Rxium', strength: '1', category: 'x', requiresPrescription: true } })).data;
  const gone = (await call('POST', '/medicines', { token: ownerToken, body: { name: 'E2E Gone', genericName: 'Goneium', strength: '1', category: 'x' } })).data;
  await call('PUT', `/pharmacy-admin/inventory/${plain.id}`, { token: ownerToken, body: { price: 10, available: true } });
  await call('PUT', `/pharmacy-admin/inventory/${rx.id}`, { token: ownerToken, body: { price: 25.5, available: true } });
  await call('PUT', `/pharmacy-admin/inventory/${gone.id}`, { token: ownerToken, body: { price: 5, available: false } });

  const pid = ph.data.id;
  const pt = patient.token;

  // ---- validation / permissions on create
  let r = await call('POST', '/orders', { body: {} });
  check('create order without token -> 401', r.status === 401, r.status);
  r = await call('POST', '/orders', { token: ownerToken, body: { pharmacyId: pid, fulfillment: 'pickup', items: [{ medicineId: plain.id, quantity: 1 }] } });
  check('pharmacy admin cannot place orders -> 403', r.status === 403, r.status);
  r = await call('POST', '/orders', { token: pt, body: { pharmacyId: pid, fulfillment: 'delivery', items: [{ medicineId: plain.id, quantity: 1 }] } });
  check('delivery without address -> 400', r.status === 400, r.status);
  r = await call('POST', '/orders', { token: pt, body: { pharmacyId: pid, fulfillment: 'pickup', items: [{ medicineId: plain.id, quantity: 0 }] } });
  check('quantity 0 -> 400', r.status === 400, r.status);
  r = await call('POST', '/orders', { token: pt, body: { pharmacyId: pid, fulfillment: 'pickup', items: [{ medicineId: gone.id, quantity: 1 }] } });
  check('unavailable medicine -> 400', r.status === 400, r.status + JSON.stringify(r.data));
  r = await call('POST', '/orders', { token: pt, body: { pharmacyId: ph2.data.id, fulfillment: 'pickup', items: [{ medicineId: plain.id, quantity: 1 }] } });
  check('medicine not sold by that pharmacy -> 400', r.status === 400, r.status);
  r = await call('POST', '/orders', { token: pt, body: { pharmacyId: 999999, fulfillment: 'pickup', items: [{ medicineId: plain.id, quantity: 1 }] } });
  check('unknown pharmacy -> 404', r.status === 404, r.status);

  // ---- plain order, full pickup lifecycle
  r = await call('POST', '/orders', { token: pt, body: { pharmacyId: pid, fulfillment: 'pickup', items: [{ medicineId: plain.id, quantity: 2 }, { medicineId: plain.id, quantity: 1 }] } });
  check('plain order created as pending', r.status === 201 && r.data.status === 'pending', JSON.stringify(r.data));
  check('duplicate lines merged, total = 30', r.data.items.length === 1 && r.data.items[0].quantity === 3 && r.data.total === 30, JSON.stringify(r.data));
  const o1 = r.data.id;

  r = await call('GET', `/orders/${o1}`, { token: other.token });
  check("other patient cannot read my order -> 404", r.status === 404, r.status);
  r = await call('GET', `/pharmacy-admin/orders/${o1}`, { token: outsiderToken });
  check("other pharmacy cannot see this order -> 404", r.status === 404, r.status);
  r = await call('GET', '/pharmacy-admin/orders?status=pending', { token: ownerToken });
  check('pharmacy lists pending orders', r.status === 200 && r.data.some((o) => o.id === o1), JSON.stringify(r.data));

  r = await call('PATCH', `/pharmacy-admin/orders/${o1}/status`, { token: ownerToken, body: { status: 'completed' } });
  check('cannot skip pending -> completed (409)', r.status === 409, r.status);
  for (const s of ['confirmed', 'preparing', 'ready', 'completed']) {
    r = await call('PATCH', `/pharmacy-admin/orders/${o1}/status`, { token: ownerToken, body: { status: s } });
    check(`pickup flow -> ${s}`, r.status === 200 && r.data.status === s, JSON.stringify(r.data));
  }
  r = await call('POST', `/orders/${o1}/cancel`, { token: pt });
  check('cannot cancel completed order (409)', r.status === 409, r.status);

  // ---- price snapshot: later price change must not alter the order
  await call('PUT', `/pharmacy-admin/inventory/${plain.id}`, { token: ownerToken, body: { price: 99, available: true } });
  r = await call('GET', `/orders/${o1}`, { token: pt });
  check('order keeps the price from when it was placed', r.data.total === 30 && r.data.items[0].unitPrice === 10, JSON.stringify(r.data));
  await call('PUT', `/pharmacy-admin/inventory/${plain.id}`, { token: ownerToken, body: { price: 10, available: true } });

  // ---- pharmacy profile, hours, delivery zones
  r = await call('GET', `/pharmacies/${pid}`);
  check('new pharmacy: no hours published -> openNow null, delivery off', r.status === 200 && r.data.openNow === null && r.data.deliveryAvailable === false && r.data.hours.length === 0, JSON.stringify(r.data));
  r = await call('GET', '/pharmacies/999999');
  check('unknown pharmacy details -> 404', r.status === 404, r.status);
  r = await call('PUT', '/pharmacy-admin/pharmacy', { token: pt, body: { phone: '1' } });
  check('patient cannot edit pharmacy -> 403', r.status === 403, r.status);
  r = await call('PUT', '/pharmacy-admin/pharmacy', { token: ownerToken, body: { latitude: 95, longitude: 10 } });
  check('latitude out of range -> 400', r.status === 400, r.status);
  r = await call('PUT', '/pharmacy-admin/pharmacy', { token: ownerToken, body: { latitude: 31.9 } });
  check('latitude without longitude -> 400', r.status === 400, r.status);
  r = await call('PUT', '/pharmacy-admin/pharmacy', { token: ownerToken, body: { phone: 'abc' } });
  check('bad phone -> 400', r.status === 400, r.status);
  r = await call('PUT', '/pharmacy-admin/pharmacy', { token: ownerToken, body: {} });
  check('empty update -> 400', r.status === 400, r.status);
  r = await call('PUT', '/pharmacy-admin/pharmacy', { token: ownerToken, body: { address: '1 Main St', phone: '+970 2 000 0000', latitude: 31.9, longitude: 35.2, deliveryAvailable: true } });
  check('pharmacy profile saved', r.status === 200 && r.data.address === '1 Main St' && r.data.latitude === 31.9 && r.data.deliveryAvailable === true && r.data.name === 'E2E Pharmacy', JSON.stringify(r.data));

  const allDays = [0, 1, 2, 3, 4, 5, 6].map((day) => ({ day, opens: '00:00', closes: '23:59' }));
  r = await call('PUT', '/pharmacy-admin/hours', { token: ownerToken, body: [{ day: 0, opens: '21:00', closes: '08:00' }] });
  check('opens after closes -> 400', r.status === 400, r.status);
  r = await call('PUT', '/pharmacy-admin/hours', { token: ownerToken, body: [{ day: 0, opens: '8:00', closes: '9:00' }] });
  check('bad time format -> 400', r.status === 400, r.status);
  r = await call('PUT', '/pharmacy-admin/hours', { token: ownerToken, body: [{ day: 0, closed: true }, { day: 0, closed: true }] });
  check('duplicate day -> 400', r.status === 400, r.status);
  r = await call('PUT', '/pharmacy-admin/hours', { token: ownerToken, body: allDays });
  check('open all day, every day -> openNow true', r.status === 200 && r.data.hours.length === 7 && r.data.openNow === true, JSON.stringify(r.data));
  r = await call('PUT', '/pharmacy-admin/hours', { token: ownerToken, body: [0, 1, 2, 3, 4, 5, 6].map((day) => ({ day, closed: true })) });
  check('closed every day -> openNow false', r.status === 200 && r.data.openNow === false && r.data.hours[0].opens === null, JSON.stringify(r.data));
  r = await call('PUT', '/pharmacy-admin/hours', { token: ownerToken, body: allDays });

  r = await call('PUT', '/pharmacy-admin/delivery-zones', { token: ownerToken, body: [{ area: 'Zone A', fee: -1 }] });
  check('negative fee -> 400', r.status === 400, r.status);
  r = await call('PUT', '/pharmacy-admin/delivery-zones', { token: ownerToken, body: [{ area: 'Zone A', fee: 5 }, { area: 'Zone A', fee: 6 }] });
  check('duplicate zone -> 400', r.status === 400, r.status);
  r = await call('PUT', '/pharmacy-admin/delivery-zones', { token: ownerToken, body: [{ area: 'Zone A', fee: 5 }, { area: 'Zone B', fee: 12.5 }] });
  check('delivery zones saved', r.status === 200 && r.data.deliveryZones.length === 2 && r.data.deliveryZones[1].fee === 12.5, JSON.stringify(r.data));

  r = await call('GET', '/pharmacies?delivery=true');
  check('list filter delivery=true includes it and shows openNow', r.status === 200 && r.data.some((p) => p.id === pid && p.openNow === true), JSON.stringify(r.data));
  r = await call('GET', `/pharmacies?delivery=true`);
  check('pharmacy without delivery excluded from delivery=true', !r.data.some((p) => p.id === ph2.data.id), JSON.stringify(r.data));

  // ---- delivery orders use zones and fees
  const delivery = (extra) => ({ pharmacyId: pid, fulfillment: 'delivery', deliveryAddress: '1 Test St', items: [{ medicineId: plain.id, quantity: 1 }], ...extra });
  r = await call('POST', '/orders', { token: pt, body: delivery({}) });
  check('delivery without deliveryArea -> 400', r.status === 400, r.status);
  r = await call('POST', '/orders', { token: pt, body: delivery({ deliveryArea: 'Nowhere' }) });
  check('delivery to an unserved area -> 400', r.status === 400, r.status);
  r = await call('POST', '/orders', { token: pt, body: { pharmacyId: ph2.data.id, fulfillment: 'delivery', deliveryAddress: 'x', deliveryArea: 'Zone A', items: [{ medicineId: plain.id, quantity: 1 }] } });
  check('delivery from a pharmacy that does not deliver -> 400', r.status === 400, r.status);

  // ---- delivery lifecycle
  r = await call('POST', '/orders', { token: pt, body: delivery({ deliveryArea: 'Zone B' }) });
  check('delivery order: fee 12.5 added to total (22.5)', r.status === 201 && r.data.deliveryFee === 12.5 && r.data.total === 22.5 && r.data.deliveryArea === 'Zone B', JSON.stringify(r.data));
  const o2 = r.data.id;
  for (const s of ['confirmed', 'preparing']) await call('PATCH', `/pharmacy-admin/orders/${o2}/status`, { token: ownerToken, body: { status: s } });
  r = await call('PATCH', `/pharmacy-admin/orders/${o2}/status`, { token: ownerToken, body: { status: 'ready' } });
  check("delivery order cannot use 'ready' (409)", r.status === 409, r.status);
  r = await call('PATCH', `/pharmacy-admin/orders/${o2}/status`, { token: ownerToken, body: { status: 'out_for_delivery' } });
  check('delivery -> out_for_delivery', r.status === 200 && r.data.status === 'out_for_delivery', JSON.stringify(r.data));

  // ---- cancel
  r = await call('POST', '/orders', { token: pt, body: { pharmacyId: pid, fulfillment: 'pickup', items: [{ medicineId: plain.id, quantity: 1 }] } });
  r = await call('POST', `/orders/${r.data.id}/cancel`, { token: pt });
  check('patient can cancel a pending order', r.status === 200 && r.data.status === 'cancelled', JSON.stringify(r.data));

  // ---- prescription flow
  r = await call('POST', '/orders', { token: pt, body: { pharmacyId: pid, fulfillment: 'pickup', items: [{ medicineId: rx.id, quantity: 1 }, { medicineId: plain.id, quantity: 1 }] } });
  check('order with Rx medicine awaits prescription', r.status === 201 && r.data.status === 'awaiting_prescription', JSON.stringify(r.data));
  const o3 = r.data.id;
  r = await call('PATCH', `/pharmacy-admin/orders/${o3}/status`, { token: ownerToken, body: { status: 'confirmed' } });
  check('cannot confirm before prescription is approved (409)', r.status === 409, r.status);

  const pdf = () => { const f = new FormData(); f.append('file', new Blob(['%PDF-1.4 fake'], { type: 'application/pdf' }), 'rx.pdf'); return f; };
  let f = new FormData(); f.append('file', new Blob(['MZ'], { type: 'application/x-msdownload' }), 'evil.exe');
  r = await call('POST', `/orders/${o3}/prescription`, { token: pt, form: f });
  check('rejects .exe upload -> 400', r.status === 400, r.status + JSON.stringify(r.data));
  f = new FormData(); f.append('file', new Blob([Buffer.alloc(6 * 1024 * 1024)], { type: 'application/pdf' }), 'big.pdf');
  r = await call('POST', `/orders/${o3}/prescription`, { token: pt, form: f });
  check('rejects 6 MB upload -> 400', r.status === 400, r.status + JSON.stringify(r.data));
  r = await call('POST', `/orders/${o3}/prescription`, { token: pt, form: new FormData() });
  check('no file -> 400', r.status === 400, r.status);
  r = await call('POST', `/orders/${o3}/prescription`, { token: other.token, form: pdf() });
  check("other patient cannot upload to my order -> 404", r.status === 404, r.status);

  r = await call('POST', `/orders/${o3}/prescription`, { token: pt, form: pdf() });
  check('prescription uploaded (pending)', r.status === 201 && r.data.prescriptions[0].status === 'pending', JSON.stringify(r.data));
  const rx1 = r.data.prescriptions[0].id;
  r = await call('POST', `/orders/${o3}/prescription`, { token: pt, form: pdf() });
  check('second upload while one is pending -> 409', r.status === 409, r.status);

  r = await call('GET', `/prescriptions/${rx1}/file`, { token: pt });
  check('patient downloads own prescription', r.status === 200 && r.type.includes('pdf') && r.data.toString().startsWith('%PDF'), r.status + r.type);
  r = await call('GET', `/prescriptions/${rx1}/file`, { token: ownerToken });
  check('pharmacy admin downloads it', r.status === 200, r.status);
  r = await call('GET', `/prescriptions/${rx1}/file`, { token: other.token });
  check('other patient cannot download -> 404', r.status === 404, r.status);
  r = await call('GET', `/prescriptions/${rx1}/file`, { token: outsiderToken });
  check('other pharmacy cannot download -> 404', r.status === 404, r.status);
  r = await call('GET', `/prescriptions/${rx1}/file`);
  check('no token -> 401', r.status === 401, r.status);

  r = await call('POST', `/pharmacy-admin/orders/${o3}/prescriptions/${rx1}/review`, { token: ownerToken, body: { decision: 'rejected' } });
  check('rejecting without a reason -> 400', r.status === 400, r.status);
  r = await call('POST', `/pharmacy-admin/orders/${o3}/prescriptions/${rx1}/review`, { token: ownerToken, body: { decision: 'rejected', note: 'Blurry photo' } });
  check('prescription rejected, order still awaiting', r.status === 200 && r.data.prescriptions[0].status === 'rejected' && r.data.status === 'awaiting_prescription', JSON.stringify(r.data));

  r = await call('POST', `/orders/${o3}/prescription`, { token: pt, form: pdf() });
  check('patient can upload a new prescription after rejection', r.status === 201 && r.data.prescriptions.length === 2, JSON.stringify(r.data));
  const rx2 = r.data.prescriptions[1].id;
  r = await call('POST', `/pharmacy-admin/orders/${o3}/prescriptions/${rx2}/review`, { token: outsiderToken, body: { decision: 'approved' } });
  check('other pharmacy cannot review -> 404', r.status === 404, r.status);
  r = await call('POST', `/pharmacy-admin/orders/${o3}/prescriptions/${rx2}/review`, { token: ownerToken, body: { decision: 'approved' } });
  check('approving releases order to pending', r.status === 200 && r.data.status === 'pending' && r.data.prescriptions[1].status === 'approved', JSON.stringify(r.data));
  r = await call('POST', `/pharmacy-admin/orders/${o3}/prescriptions/${rx2}/review`, { token: ownerToken, body: { decision: 'approved' } });
  check('cannot review twice (409)', r.status === 409, r.status);
  r = await call('PATCH', `/pharmacy-admin/orders/${o3}/status`, { token: ownerToken, body: { status: 'confirmed' } });
  check('order can now be confirmed', r.status === 200 && r.data.status === 'confirmed', JSON.stringify(r.data));

  // ---- patient order list
  r = await call('GET', '/orders', { token: pt });
  check('patient lists own orders (4)', r.status === 200 && r.data.length === 4, r.data.length);
  r = await call('GET', '/orders', { token: other.token });
  check('other patient sees none', r.status === 200 && r.data.length === 0, r.data.length);

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((e) => { console.error(e); process.exitCode = 1; })
  .finally(async () => { await cleanup(); await pool.end(); });
