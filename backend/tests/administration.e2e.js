// Platform administration and pharmacy extras, and how they reach patients.
// Run with `node tests/run-all.js administration` against a test database.
const nodePath = require('path');
const ROOT = nodePath.resolve(__dirname, '..');
require('dotenv').config({ path: nodePath.join(ROOT, '.env') });
const pool = require('../src/config/db');

const BASE = process.env.TEST_API_URL || 'http://localhost:3000/api';
const tag = Math.floor(Math.random() * 1e9);
const emails = [];
const pharmacyIds = [];
const medicineIds = [];
const announcementIds = [];
const videoIds = [];
let failures = 0;
let total = 0;

function check(name, ok, extra = '') {
  total++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${ok ? '' : `  -> ${extra}`}`);
  if (!ok) failures++;
}

async function call(method, path, { body, token } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  const response = await fetch(BASE + path, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const data = (response.headers.get('content-type') || '').includes('json')
    ? await response.json()
    : null;
  return { status: response.status, data };
}

const is = (name, r, status) => check(name, r.status === status, `${r.status} ${JSON.stringify(r.data)}`);

async function register(prefix) {
  const email = `${prefix}${tag}@test.local`;
  const r = await call('POST', '/auth/register', { body: { name: `${prefix} ${tag}`, email, password: 'password123' } });
  if (r.status !== 201) throw new Error(JSON.stringify(r));
  emails.push(email);
  return { id: r.data.user.id, email, token: r.data.token };
}

async function cleanup() {
  const users = emails.length
    ? (await pool.query('SELECT id FROM users WHERE email IN (?)', [emails]))[0].map((u) => u.id)
    : [];
  const [mine] = await pool.query('SELECT id FROM pharmacies WHERE name LIKE ?', [`%${tag}%`]);
  pharmacyIds.push(...mine.map((p) => p.id));
  if (pharmacyIds.length) {
    await pool.query('DELETE FROM orders WHERE pharmacy_id IN (?)', [pharmacyIds]);
    await pool.query('DELETE FROM pharmacies WHERE id IN (?)', [pharmacyIds]);
  }
  if (medicineIds.length) await pool.query('DELETE FROM medicines WHERE id IN (?)', [medicineIds]);
  if (announcementIds.length) await pool.query('DELETE FROM announcements WHERE id IN (?)', [announcementIds]);
  if (videoIds.length) await pool.query('DELETE FROM videos WHERE id IN (?)', [videoIds]);
  await pool.query('DELETE FROM platform_settings');
  if (users.length) {
    await pool.query('DELETE FROM audit_log WHERE actor_id IN (?)', [users]);
    await pool.query('DELETE FROM user_addresses WHERE user_id IN (?)', [users]);
    await pool.query('DELETE FROM users WHERE id IN (?)', [users]);
  }
  await pool.query("DELETE FROM users WHERE email LIKE 'deleted-%@deleted.invalid'");
}

(async () => {
  try {
    const admin = await register('adm-platform');
    await pool.query("UPDATE users SET role = 'platform_admin' WHERE id = ?", [admin.id]);
    const A = admin.token;
    const patient = await register('adm-patient');
    const P = patient.token;
    const applicant = await register('adm-applicant');

    // ---- only the platform administrator
    is('a patient cannot read the activity log', await call('GET', '/platform-admin/audit-log', { token: P }), 403);
    is('a patient cannot send an announcement', await call('POST', '/platform-admin/announcements', { token: P, body: { audience: 'all', title: 'x', body: 'y' } }), 403);
    is('a patient cannot list all orders', await call('GET', '/platform-admin/orders', { token: P }), 403);
    is('a patient cannot change platform rules', await call('PUT', '/platform-admin/settings', { token: P, body: { maintenanceMode: true } }), 403);

    // ---- application -> pharmacy manager
    const form = { pharmacyName: `Applied ${tag}`, area: 'Test Area', address: 'Main street', phone: '0599000000', licenseNumber: `LIC-${tag}` };
    is('an application needs every field', await call('POST', '/pharmacy-applications', { token: applicant.token, body: { pharmacyName: 'x' } }), 400);
    let r = await call('POST', '/pharmacy-applications', { token: applicant.token, body: form });
    is('a patient applies to register a pharmacy', r, 201);
    const applicationId = r.data.id;
    is('only one application can wait at a time', await call('POST', '/pharmacy-applications', { token: applicant.token, body: form }), 409);
    r = await call('GET', '/platform-admin/applications?status=pending', { token: A });
    check('the administrator sees the application', r.data.some((x) => x.id === applicationId && x.applicantEmail === applicant.email), JSON.stringify(r.data));
    is('rejecting needs a reason', await call('PATCH', `/platform-admin/applications/${applicationId}`, { token: A, body: { decision: 'rejected' } }), 400);
    r = await call('PATCH', `/platform-admin/applications/${applicationId}`, { token: A, body: { decision: 'approved' } });
    is('approving creates the pharmacy', r, 200);
    const pharmacyId = r.data.pharmacyId;
    is('an application is decided once', await call('PATCH', `/platform-admin/applications/${applicationId}`, { token: A, body: { decision: 'approved' } }), 409);
    r = await call('GET', '/pharmacy-admin/pharmacy', { token: applicant.token });
    check('the applicant now manages it', r.status === 200 && r.data.id === pharmacyId, JSON.stringify(r.data));
    const M = applicant.token;

    // ---- services and products reach patients
    is('unknown services are refused', await call('PUT', '/pharmacy-admin/services', { token: M, body: { services: ['surgery'] } }), 400);
    is('the manager publishes services', await call('PUT', '/pharmacy-admin/services', { token: M, body: { services: ['vaccines', 'blood_sugar'] } }), 200);
    r = await call('GET', '/pharmacies');
    check('patients see the services in the directory', r.data.find((p) => p.id === pharmacyId)?.services.join() === 'blood_sugar,vaccines', JSON.stringify(r.data.find((p) => p.id === pharmacyId)));
    is('a product needs a positive price', await call('POST', '/pharmacy-admin/products', { token: M, body: { name: 'Cream', category: 'skin', price: 0 } }), 400);
    r = await call('POST', '/pharmacy-admin/products', { token: M, body: { name: `Cream ${tag}`, category: 'skin', price: 12.5 } });
    is('the manager adds a product', r, 201);
    const productId = r.data.id;
    r = await call('GET', `/products?search=${tag}`);
    check('patients see the product with its pharmacy', r.data.length === 1 && r.data[0].price === 12.5 && r.data[0].pharmacyId === pharmacyId, JSON.stringify(r.data));
    is('the manager hides it', await call('PUT', `/pharmacy-admin/products/${productId}`, { token: M, body: { name: `Cream ${tag}`, category: 'skin', price: 12.5, available: false } }), 200);
    r = await call('GET', `/products?search=${tag}`);
    check('an unavailable product is not shown', r.data.length === 0, JSON.stringify(r.data));

    // ---- stock -> order -> pharmacy -> platform
    r = await call('POST', '/medicines', { token: A, body: { name: `Med ${tag}`, genericName: 'g', strength: '1 mg', category: 'test' } });
    const medicineId = r.data.id;
    medicineIds.push(medicineId);
    is('the manager stocks a medicine', await call('PUT', `/pharmacy-admin/inventory/${medicineId}`, { token: M, body: { price: 10, available: true, quantity: 5 } }), 200);
    const stock = async () => (await pool.query('SELECT quantity FROM pharmacy_medicines WHERE pharmacy_id = ? AND medicine_id = ?', [pharmacyId, medicineId]))[0][0].quantity;
    const order = () => call('POST', '/orders', { token: P, body: { pharmacyId, fulfillment: 'pickup', items: [{ medicineId, quantity: 2 }] } });
    r = await order();
    is('the patient orders it', r, 201);
    const orderId = r.data.id;
    is('the manager confirms', await call('PATCH', `/pharmacy-admin/orders/${orderId}/status`, { token: M, body: { status: 'confirmed' } }), 200);
    check('stock was taken', (await stock()) === 3);
    r = await call('GET', `/platform-admin/orders?search=${orderId}`, { token: A });
    check('the administrator finds the order by number', r.data.some((o) => o.id === orderId && o.status === 'confirmed'), JSON.stringify(r.data));
    is('cancelling needs a reason', await call('POST', `/platform-admin/orders/${orderId}/cancel`, { token: A, body: {} }), 400);
    r = await call('POST', `/platform-admin/orders/${orderId}/cancel`, { token: A, body: { reason: 'Pharmacy closed' } });
    is('the administrator cancels the order', r, 200);
    check('stock is given back', (await stock()) === 5);
    r = await call('GET', `/orders/${orderId}`, { token: P });
    check('the patient sees it cancelled with the reason', r.data.status === 'cancelled' && r.data.cancelReason === 'Pharmacy closed', JSON.stringify(r.data));
    is('a finished order cannot be cancelled again', await call('POST', `/platform-admin/orders/${orderId}/cancel`, { token: A, body: { reason: 'x' } }), 409);

    // ---- complaints
    r = await call('POST', '/complaints', { token: P, body: { subject: 'Late', body: 'It was late', orderId } });
    is('the patient complains about the order', r, 201);
    const complaintId = r.data.id;
    is("someone else's order cannot be used", await call('POST', '/complaints', { token: (await register('adm-other')).token, body: { subject: 's', body: 'b', orderId } }), 404);
    r = await call('PATCH', `/platform-admin/complaints/${complaintId}`, { token: A, body: { status: 'closed', priority: 'high', reply: 'Sorry' } });
    check('the administrator answers', r.status === 200 && r.data.status === 'closed' && r.data.priority === 'high', JSON.stringify(r.data));
    r = await call('GET', '/complaints', { token: P });
    check('the patient reads the answer', r.data[0].reply === 'Sorry' && r.data[0].status === 'closed', JSON.stringify(r.data));

    // ---- announcements and videos
    r = await call('POST', '/platform-admin/announcements', { token: A, body: { audience: 'pharmacies', title: `Managers ${tag}`, body: 'b' } });
    is('an announcement for managers', r, 201);
    announcementIds.push(r.data.id);
    check('managers receive it', (await call('GET', '/announcements', { token: M })).data.some((x) => x.title === `Managers ${tag}`));
    check('patients do not', !(await call('GET', '/announcements', { token: P })).data.some((x) => x.title === `Managers ${tag}`));
    is('only web links for videos', await call('POST', '/platform-admin/videos', { token: A, body: { titleArabic: 'a', titleEnglish: 'b', url: 'javascript:alert(1)' } }), 400);
    r = await call('POST', '/platform-admin/videos', { token: A, body: { titleArabic: `فيديو ${tag}`, titleEnglish: 'Video', url: 'https://example.org/v' } });
    is('a video is added', r, 201);
    videoIds.push(r.data.id);
    check('patients see the video', (await call('GET', '/videos')).data.some((v) => v.titleArabic === `فيديو ${tag}`));

    // ---- medicines
    r = await call('PUT', `/platform-admin/medicines/${medicineId}`, { token: A, body: { name: `Renamed ${tag}`, genericName: 'g', strength: '2 mg', category: 'test', requiresPrescription: false } });
    is('the administrator edits a medicine', r, 200);
    is('a medicine in past orders cannot be deleted', await call('DELETE', `/platform-admin/medicines/${medicineId}`, { token: A }), 409);
    r = await call('POST', '/medicines', { token: A, body: { name: `Unused ${tag}`, genericName: 'g', strength: '1 mg', category: 'test' } });
    is('an unused one can', await call('DELETE', `/platform-admin/medicines/${r.data.id}`, { token: A }), 204);

    // ---- suspending a pharmacy
    is('the administrator edits the pharmacy', await call('PUT', `/platform-admin/pharmacies/${pharmacyId}`, { token: A, body: { name: `Edited ${tag}`, area: 'Test Area' } }), 200);
    is('and suspends it', await call('PATCH', `/platform-admin/pharmacies/${pharmacyId}/suspension`, { token: A, body: { suspended: true } }), 200);
    check('it leaves the directory', !(await call('GET', '/pharmacies')).data.some((p) => p.id === pharmacyId));
    is('its page is gone', await call('GET', `/pharmacies/${pharmacyId}`), 404);
    check('its price is not offered', (await call('GET', `/medicines/${medicineId}/offers`)).data.length === 0);
    is('it takes no orders', await order(), 404);
    r = await call('GET', '/pharmacy-admin/pharmacy', { token: M });
    check('its manager is told', r.status === 200 && r.data.suspended === true, JSON.stringify(r.data));
    is('restoring it', await call('PATCH', `/platform-admin/pharmacies/${pharmacyId}/suspension`, { token: A, body: { suspended: false } }), 200);
    is('it takes orders again', await order(), 201);

    // ---- platform rules
    is('unknown rules are refused', await call('PUT', '/platform-admin/settings', { token: A, body: { freeEverything: true } }), 400);
    await call('PUT', '/platform-admin/settings', { token: A, body: { maintenanceMode: true, donationsOpen: false, acceptApplications: false } });
    r = await call('GET', '/platform');
    check('the app can read the rules', r.data.maintenanceMode === true && r.data.donationsOpen === false, JSON.stringify(r.data));
    is('maintenance stops new orders', await order(), 409);
    is('donations can be paused', await call('POST', '/donations', { token: P, body: { medicineName: 'a', strength: 'b', form: 'c', quantity: 'd', expiryDate: '2099-01-01', approximateArea: 'e' } }), 409);
    is('applications can be paused', await call('POST', '/pharmacy-applications', { token: P, body: form }), 409);
    await call('PUT', '/platform-admin/settings', { token: A, body: { maintenanceMode: false, donationsOpen: true, acceptApplications: true, deliveryEnabled: false } });
    is('delivery can be paused', await call('POST', '/orders', { token: P, body: { pharmacyId, fulfillment: 'delivery', deliveryAddress: 'a', deliveryArea: 'b', items: [{ medicineId, quantity: 1 }] } }), 400);

    // ---- accounts
    r = await call('POST', '/platform-admin/users', { token: A, body: { name: 'Made', email: `made${tag}@test.local`, password: 'password123' } });
    is('the administrator creates a patient', r, 201);
    emails.push(`made${tag}@test.local`);
    const made = r.data.id;
    const login = (password) => call('POST', '/auth/login', { body: { email: `made${tag}@test.local`, password } });
    const madeToken = (await login('password123')).data.token;
    is('nobody suspends themselves', await call('PATCH', `/platform-admin/users/${admin.id}/suspension`, { token: A, body: { suspended: true } }), 400);
    is('suspending an account', await call('PATCH', `/platform-admin/users/${made}/suspension`, { token: A, body: { suspended: true } }), 200);
    is('its open session stops working', await call('GET', '/orders', { token: madeToken }), 401);
    is('and it cannot sign in', await login('password123'), 403);
    await call('PATCH', `/platform-admin/users/${made}/suspension`, { token: A, body: { suspended: false } });
    r = await call('POST', `/platform-admin/users/${made}/reset-password`, { token: A });
    is('resetting a password', r, 200);
    is('the old password stops working', await login('password123'), 401);
    is('the temporary one works', await login(r.data.temporaryPassword), 200);
    is('an account with an order in progress is kept', await call('DELETE', `/platform-admin/users/${patient.id}`, { token: A }), 409);
    is('deleting an account', await call('DELETE', `/platform-admin/users/${made}`, { token: A }), 204);
    r = await call('GET', '/platform-admin/users', { token: A });
    check('it leaves the list', !r.data.some((u) => u.id === made));
    is('and cannot sign in', await login('password123'), 401);

    r = await call('GET', '/platform-admin/audit-log', { token: A });
    const actions = new Set(r.data.map((e) => e.action));
    check('the log records what was done', ['application_approved', 'order_cancelled', 'pharmacy_suspended', 'user_deleted', 'medicine_deleted', 'setting_on'].every((a) => actions.has(a)), [...actions].join());
    r = await call('GET', '/platform-admin/audit-log?filter=deletions', { token: A });
    check('deletions can be filtered', r.data.length > 0 && r.data.every((e) => e.action.endsWith('deleted')), JSON.stringify(r.data));
  } catch (err) {
    failures++;
    console.error(err);
  } finally {
    await cleanup().catch((err) => console.error('cleanup failed', err.message));
    await pool.end();
  }
  console.log(failures ? `${failures} of ${total} FAILED` : `all ${total} checks passed`);
  process.exit(failures ? 1 : 0);
})();
