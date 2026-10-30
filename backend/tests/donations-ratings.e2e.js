// Donations (with photos and review) and pharmacy ratings.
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
    "SELECT photo_file FROM donations WHERE photo_file IS NOT NULL AND user_id IN (SELECT id FROM users WHERE email LIKE '%@test.local')",
  );
  for (const { photo_file } of files) fs.rmSync(`${ROOT}/uploads/donations/${photo_file}`, { force: true });
  await pool.query("DELETE FROM orders WHERE user_id IN (SELECT id FROM users WHERE email LIKE '%@test.local')");
  await pool.query("DELETE FROM pharmacies WHERE name LIKE 'E2E Pharmacy%'");
  await pool.query("DELETE FROM medicines WHERE name LIKE 'E2E %'");
  await pool.query("DELETE FROM users WHERE email LIKE '%@test.local'");
  const [[left]] = await pool.query(
    `SELECT (SELECT COUNT(*) FROM users) users, (SELECT COUNT(*) FROM orders) orders,
            (SELECT COUNT(*) FROM ratings) ratings, (SELECT COUNT(*) FROM donations) donations,
            (SELECT COUNT(*) FROM pharmacies) pharmacies, (SELECT COUNT(*) FROM medicines) medicines`,
  );
  console.log('after cleanup:', JSON.stringify(left));
  console.log('leftover donation photos:', fs.existsSync(`${ROOT}/uploads/donations`) ? fs.readdirSync(`${ROOT}/uploads/donations`).length : 0);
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
  const data = res.status === 204 ? null : type.includes('json') ? await res.json() : Buffer.from(await res.arrayBuffer());
  return { status: res.status, data, type };
}

async function register(name) {
  const email = `${name}${tag}@test.local`;
  const r = await call('POST', '/auth/register', { body: { name: `${name} Familyname`, email, password: 'password123' } });
  return { id: r.data.user.id, email, token: r.data.token };
}
const login = async (email) =>
  (await call('POST', '/auth/login', { body: { email, password: 'password123' } })).data.token;

(async () => {
  const today = palestineNow().date;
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

  // ================= ratings =================
  const med = (await call('POST', '/medicines', { token: ownerToken, body: { name: 'E2E Rated Med', genericName: 'Ratium', strength: '1', category: 'x' } })).data;
  await call('PUT', `/pharmacy-admin/inventory/${med.id}`, { token: ownerToken, body: { price: 10 } });
  const makeOrder = async () => (await call('POST', '/orders', { token: T, body: { pharmacyId: pid, fulfillment: 'pickup', items: [{ medicineId: med.id, quantity: 1 }] } })).data.id;
  const complete = async (id) => { for (const s of ['confirmed', 'preparing', 'ready', 'completed']) await call('PATCH', `/pharmacy-admin/orders/${id}/status`, { token: ownerToken, body: { status: s } }); };

  const o1 = await makeOrder();
  let r = await call('PUT', `/orders/${o1}/rating`, { token: T, body: { stars: 5 } });
  check('cannot rate an order that is not completed -> 409', r.status === 409, r.status);
  await complete(o1);
  for (const stars of [0, 6, 1.5, '5', undefined]) {
    r = await call('PUT', `/orders/${o1}/rating`, { token: T, body: { stars } });
    check(`stars=${stars} -> 400`, r.status === 400, r.status);
  }
  r = await call('PUT', `/orders/${o1}/rating`, { token: other.token, body: { stars: 5 } });
  check("other patient cannot rate my order -> 404", r.status === 404, r.status);
  r = await call('PUT', `/orders/${o1}/rating`, { token: ownerToken, body: { stars: 5 } });
  check('pharmacy admin cannot rate -> 403', r.status === 403, r.status);
  r = await call('PUT', `/orders/${o1}/rating`);
  check('rating without token -> 401', r.status === 401, r.status);
  r = await call('GET', `/orders/${o1}/rating`, { token: T });
  check('unrated order -> GET rating 404', r.status === 404, r.status);

  r = await call('PUT', `/orders/${o1}/rating`, { token: T, body: { stars: 5, comment: '  Great service  ' } });
  check('rating created (201), comment trimmed', r.status === 201 && r.data.stars === 5 && r.data.comment === 'Great service', JSON.stringify(r.data));
  r = await call('PUT', `/orders/${o1}/rating`, { token: T, body: { stars: 4, comment: 'Good' } });
  check('rating again changes it (200)', r.status === 200 && r.data.stars === 4, JSON.stringify(r.data));
  r = await call('GET', `/orders/${o1}`, { token: T });
  check('order shows its rating', r.data.rating && r.data.rating.stars === 4, JSON.stringify(r.data.rating));
  r = await call('GET', `/pharmacies/${pid}`);
  check('pharmacy detail: average 4, count 1 (not 2)', r.data.averageRating === 4 && r.data.ratingCount === 1, JSON.stringify(r.data));

  const o2 = await makeOrder();
  await complete(o2);
  await call('PUT', `/orders/${o2}/rating`, { token: T, body: { stars: 1 } });
  r = await call('GET', '/pharmacies');
  const listed = r.data.find((p) => p.id === pid);
  check('pharmacy list: average 2.5, count 2', listed.averageRating === 2.5 && listed.ratingCount === 2, JSON.stringify(listed));
  r = await call('GET', '/pharmacies');
  const unrated = r.data.find((p) => p.id !== pid);
  check('pharmacy with no ratings -> average null, count 0', unrated.averageRating === null && unrated.ratingCount === 0, JSON.stringify(unrated));

  r = await call('GET', `/pharmacies/${pid}/ratings`);
  check('ratings list: average, breakdown, newest first, first name only', r.status === 200 && r.data.average === 2.5 && r.data.count === 2 && r.data.breakdown['4'] === 1 && r.data.breakdown['1'] === 1 && r.data.breakdown['5'] === 0 && r.data.ratings[0].stars === 1 && r.data.ratings[0].reviewer === 'patient' && !('user_id' in r.data.ratings[0]), JSON.stringify(r.data));
  r = await call('GET', `/pharmacies/${pid}/ratings?limit=1&offset=1`);
  check('pagination: limit 1 offset 1 -> the older rating', r.data.ratings.length === 1 && r.data.ratings[0].stars === 4 && r.data.count === 2, JSON.stringify(r.data));
  r = await call('GET', `/pharmacies/${pid}/ratings?limit=0`);
  check('limit=0 -> 400', r.status === 400, r.status);
  r = await call('GET', '/pharmacies/999999/ratings');
  check('ratings of unknown pharmacy -> 404', r.status === 404, r.status);

  const ratingId = (await call('GET', `/orders/${o2}/rating`, { token: T })).data.id;
  r = await call('DELETE', `/platform-admin/ratings/${ratingId}`, { token: ownerToken });
  check('pharmacy admin cannot delete ratings -> 403', r.status === 403, r.status);
  r = await call('DELETE', `/platform-admin/ratings/${ratingId}`, { token: adminToken });
  check('platform admin removes a rating (204)', r.status === 204, r.status);
  r = await call('DELETE', `/platform-admin/ratings/${ratingId}`, { token: adminToken });
  check('removing it again -> 404', r.status === 404, r.status);
  r = await call('DELETE', `/orders/${o1}/rating`, { token: T });
  check('patient deletes own rating (204)', r.status === 204, r.status);
  r = await call('DELETE', `/orders/${o1}/rating`, { token: T });
  check('deleting twice -> 404', r.status === 404, r.status);
  r = await call('GET', `/pharmacies/${pid}`);
  check('averages reset after deletions', r.data.averageRating === null && r.data.ratingCount === 0, JSON.stringify(r.data));

  // ================= donations =================
  const donation = (extra = {}) => ({ medicineName: 'Paracetamol', strength: '500 mg', form: 'أقراص', quantity: '2 boxes', expiryDate: addDays(today, 200), approximateArea: 'رام الله', ...extra });
  r = await call('POST', '/donations', { body: donation() });
  check('donation needs a token -> 401', r.status === 401, r.status);
  for (const missing of ['medicineName', 'strength', 'form', 'quantity', 'approximateArea']) {
    r = await call('POST', '/donations', { token: T, body: donation({ [missing]: '  ' }) });
    check(`missing ${missing} -> 400`, r.status === 400, r.status);
  }
  r = await call('POST', '/donations', { token: T, body: donation({ expiryDate: '31/01/2027' }) });
  check('bad expiry format -> 400', r.status === 400, r.status);
  r = await call('POST', '/donations', { token: T, body: donation({ expiryDate: addDays(today, -1) }) });
  check('expired medicine -> 400', r.status === 400, r.status);

  r = await call('POST', '/donations', { token: T, body: donation({ storageConditions: 'Cool, dry', notes: 'Unopened' }) });
  check('JSON donation created, pending_review, no photo', r.status === 201 && r.data.status === 'pending_review' && r.data.hasPhoto === false && r.data.storageConditions === 'Cool, dry' && r.data.donorName === 'patient', JSON.stringify(r.data));
  const d1 = r.data.id;

  const png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==', 'base64');
  const photoForm = (fields, blob, filename) => {
    const f = new FormData();
    for (const [k, v] of Object.entries(fields)) f.append(k, v);
    f.append('photo', blob, filename);
    return f;
  };
  r = await call('POST', '/donations', { token: T, form: photoForm(donation(), new Blob([png], { type: 'image/png' }), 'box.png') });
  check('multipart donation with photo created', r.status === 201 && r.data.hasPhoto === true, JSON.stringify(r.data));
  const d2 = r.data.id;
  r = await call('POST', '/donations', { token: T, form: photoForm(donation(), new Blob(['%PDF-1.4'], { type: 'application/pdf' }), 'x.pdf') });
  check('PDF as package photo -> 400', r.status === 400, r.status + JSON.stringify(r.data));
  r = await call('POST', '/donations', { token: T, form: photoForm(donation(), new Blob([Buffer.alloc(6 * 1024 * 1024)], { type: 'image/png' }), 'big.png') });
  check('6 MB photo -> 400', r.status === 400, r.status);
  r = await call('POST', '/donations', { token: T, form: photoForm({ medicineName: 'x' }, new Blob([png], { type: 'image/png' }), 'box.png') });
  check('multipart with missing fields -> 400 (photo discarded)', r.status === 400, r.status);

  r = await call('GET', '/donations', { token: T });
  check('I see my 2 donations, newest first', r.status === 200 && r.data.length === 2 && r.data[0].id === d2, JSON.stringify(r.data.map((d) => d.id)));
  r = await call('GET', '/donations', { token: other.token });
  check('other user sees none', r.data.length === 0, JSON.stringify(r.data));
  r = await call('GET', `/donations/${d1}`, { token: other.token });
  check("other user cannot open my donation -> 404", r.status === 404, r.status);
  r = await call('GET', `/donations/${d1}`, { token: ownerToken });
  check('a reviewer (pharmacy admin) can open it', r.status === 200 && r.data.id === d1, r.status);

  r = await call('GET', `/donations/${d2}/photo`, { token: T });
  check('owner downloads the photo', r.status === 200 && r.type.includes('png') && Buffer.compare(r.data, png) === 0, r.status + r.type);
  r = await call('GET', `/donations/${d2}/photo`, { token: adminToken });
  check('platform admin downloads the photo', r.status === 200, r.status);
  r = await call('GET', `/donations/${d2}/photo`, { token: other.token });
  check('other user cannot download -> 404', r.status === 404, r.status);
  r = await call('GET', `/donations/${d1}/photo`, { token: T });
  check('donation without photo -> 404', r.status === 404, r.status);
  r = await call('GET', `/donations/${d2}/photo`);
  check('photo without token -> 401', r.status === 401, r.status);

  // review
  r = await call('GET', '/donation-review', { token: T });
  check('patient cannot use the review queue -> 403', r.status === 403, r.status);
  r = await call('GET', '/donation-review?status=nope', { token: ownerToken });
  check('bad status filter -> 400', r.status === 400, r.status);
  r = await call('GET', '/donation-review?status=pending_review', { token: ownerToken });
  check('reviewer sees pending donations, oldest first', r.status === 200 && r.data.length === 2 && r.data[0].id === d1, JSON.stringify(r.data.map((d) => d.id)));
  r = await call('GET', '/platform-admin/stats', { token: adminToken });
  check('stats count donations to review (2)', r.data.donationsToReview === 2, JSON.stringify(r.data));

  const review = (id, body, token = ownerToken) => call('PATCH', `/donation-review/${id}`, { token, body });
  r = await review(d1, { status: 'preliminarily_accepted' }, T);
  check('patient cannot review -> 403', r.status === 403, r.status);
  r = await review(d1, { status: 'preliminarily_accepted' });
  check('cannot jump pending -> accepted (409)', r.status === 409, r.status);
  r = await review(d1, { status: 'under_review' });
  check('pending -> under_review', r.status === 200 && r.data.status === 'under_review', JSON.stringify(r.data));
  r = await review(d1, { status: 'rejected' });
  check('rejecting without a reason -> 400', r.status === 400, r.status);
  r = await review(d1, { status: 'preliminarily_accepted', note: 'Looks fine, bring it to the pharmacy' });
  check('under_review -> preliminarily_accepted with note', r.status === 200 && r.data.status === 'preliminarily_accepted' && r.data.reviewNote.startsWith('Looks fine') && r.data.reviewedAt, JSON.stringify(r.data));
  r = await review(d1, { status: 'rejected', note: 'changed my mind' });
  check('accepted is final (409)', r.status === 409, r.status);
  r = await review(d2, { status: 'rejected', note: 'Box is damaged' }, adminToken);
  check('pending -> rejected with reason (platform admin)', r.status === 200 && r.data.status === 'rejected', JSON.stringify(r.data));
  r = await call('GET', `/donations/${d2}`, { token: T });
  check('donor sees the rejection reason', r.data.status === 'rejected' && r.data.reviewNote === 'Box is damaged', JSON.stringify(r.data));
  r = await review(999999, { status: 'under_review' });
  check('unknown donation -> 404', r.status === 404, r.status);
  r = await call('GET', '/donation-review?status=rejected', { token: ownerToken });
  check('status filter works', r.data.length === 1 && r.data[0].id === d2, JSON.stringify(r.data));

  // withdraw
  r = await call('DELETE', `/donations/${d1}`, { token: T });
  check('cannot withdraw a reviewed donation (409)', r.status === 409, r.status);
  r = await call('POST', '/donations', { token: T, form: photoForm(donation(), new Blob([png], { type: 'image/png' }), 'again.png') });
  const d3 = r.data.id;
  const filesBefore = fs.readdirSync(`${ROOT}/uploads/donations`).length;
  r = await call('DELETE', `/donations/${d3}`, { token: other.token });
  check("other user cannot withdraw mine -> 404", r.status === 404, r.status);
  r = await call('DELETE', `/donations/${d3}`, { token: T });
  check('withdraw a pending donation (204)', r.status === 204, r.status);
  check('its photo file is deleted too', fs.readdirSync(`${ROOT}/uploads/donations`).length === filesBefore - 1);
  r = await call('GET', `/donations/${d3}`, { token: T });
  check('withdrawn donation is gone (404)', r.status === 404, r.status);

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((e) => { console.error(e); process.exitCode = 1; })
  .finally(async () => { await cleanup(); await pool.end(); });
