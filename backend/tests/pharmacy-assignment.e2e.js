// Pharmacy manager assignment cardinality, lifecycle and tenant isolation.
// Run with `node tests/run-all.js pharmacy-assignment` against a test database.
const nodePath = require('path');
const ROOT = nodePath.resolve(__dirname, '..');
require('dotenv').config({ path: nodePath.join(ROOT, '.env') });
const pool = require('../src/config/db');

const BASE = process.env.TEST_API_URL || 'http://localhost:3000/api';
const tag = Math.floor(Math.random() * 1e9);
const createdPharmacies = [];
const createdMedicines = [];
const createdEmails = [];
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

async function register(prefix) {
  const email = `${prefix}${tag}@test.local`;
  const response = await call('POST', '/auth/register', {
    body: { name: `${prefix} ${tag}`, email, password: 'password123' },
  });
  if (response.status !== 201 && response.status !== 200) throw new Error(JSON.stringify(response));
  createdEmails.push(email);
  return { id: response.data.user.id, email, token: response.data.token };
}

async function login(email) {
  const response = await call('POST', '/auth/login', { body: { email, password: 'password123' } });
  if (response.status !== 200) throw new Error(JSON.stringify(response));
  return response.data.token;
}

async function createPharmacy(token, name, adminUserId) {
  const response = await call('POST', '/platform-admin/pharmacies', {
    token,
    body: { name: `${name} ${tag}`, area: 'Assignment Test', adminUserId },
  });
  if (response.status === 201) createdPharmacies.push(response.data.id);
  return response;
}

async function cleanup() {
  if (createdPharmacies.length) {
    await pool.query('DELETE FROM orders WHERE pharmacy_id IN (?)', [createdPharmacies]);
    await pool.query('DELETE FROM pharmacies WHERE id IN (?)', [createdPharmacies]);
  }
  if (createdMedicines.length) {
    await pool.query('DELETE FROM medicines WHERE id IN (?)', [createdMedicines]);
  }
  if (createdEmails.length) {
    await pool.query('DELETE FROM users WHERE email IN (?)', [createdEmails]);
  }
}

(async () => {
  try {
    const platform = await register('assignment-platform');
    await pool.query("UPDATE users SET role = 'platform_admin' WHERE id = ?", [platform.id]);
    const platformToken = await login(platform.email);
    const managerA = await register('assignment-a');
    const managerB = await register('assignment-b');
    const replacement = await register('assignment-c');
    const unassigned = await register('assignment-d');

    let response = await call('POST', '/platform-admin/pharmacies', {
      token: platformToken,
      body: { name: `Missing manager ${tag}`, area: 'Assignment Test' },
    });
    check('creation requires an initial manager', response.status === 400, JSON.stringify(response));

    response = await createPharmacy(platformToken, 'Assignment A', managerA.id);
    check('creates pharmacy and promotes its patient manager atomically', response.status === 201 && response.data.adminUserId === managerA.id, JSON.stringify(response));
    const pharmacyA = response.data.id;

    response = await createPharmacy(platformToken, 'Assignment duplicate', managerA.id);
    check('one user cannot be assigned to a second pharmacy during creation', response.status === 409, JSON.stringify(response));

    response = await createPharmacy(platformToken, 'Assignment B', managerB.id);
    check('a second patient can be assigned to a second pharmacy', response.status === 201, JSON.stringify(response));
    const pharmacyB = response.data.id;

    response = await call('PUT', `/platform-admin/pharmacies/${pharmacyB}/admin`, {
      token: platformToken,
      body: { userId: managerA.id },
    });
    check('an already-assigned manager cannot be assigned elsewhere', response.status === 409, JSON.stringify(response));

    response = await call('PUT', `/platform-admin/pharmacies/${pharmacyB}/admin`, {
      token: platformToken,
      body: { userId: platform.id },
    });
    check('platform admins cannot be assigned as pharmacy managers', response.status === 409, JSON.stringify(response));

    response = await call('POST', '/platform-admin/pharmacies', {
      token: platformToken,
      body: { name: `Platform as manager ${tag}`, area: 'Assignment Test', adminUserId: platform.id },
    });
    check('platform admin cannot be promoted through pharmacy creation', response.status === 409, JSON.stringify(response));

    response = await call('PATCH', `/platform-admin/users/${unassigned.id}/role`, {
      token: platformToken,
      body: { role: 'pharmacy_admin' },
    });
    check('role endpoint cannot create an unassigned pharmacy admin', response.status === 400, JSON.stringify(response));

    response = await call('GET', '/pharmacy-admin/pharmacy', { token: unassigned.token });
    check('unassigned patient cannot access pharmacy-admin endpoints', response.status === 403, JSON.stringify(response));

    response = await call('PUT', `/platform-admin/pharmacies/${pharmacyA}/admin`, {
      token: platformToken,
      body: { userId: replacement.id },
    });
    check('reassignment succeeds with an unassigned patient', response.status === 200 && response.data.adminUserId === replacement.id, JSON.stringify(response));
    const [[afterSwap]] = await pool.query(
      `SELECT p.admin_user_id AS managerId, old_user.role AS oldRole, new_user.role AS newRole
         FROM pharmacies p JOIN users old_user ON old_user.id = ?
         JOIN users new_user ON new_user.id = ? WHERE p.id = ?`,
      [managerA.id, replacement.id, pharmacyA],
    );
    check('reassignment downgrades old manager and promotes replacement consistently', afterSwap.managerId === replacement.id && afterSwap.oldRole === 'patient' && afterSwap.newRole === 'pharmacy_admin', JSON.stringify(afterSwap));

    response = await call('GET', '/pharmacy-admin/pharmacy', { token: managerA.token });
    check('former manager loses pharmacy-admin access', response.status === 403, JSON.stringify(response));
    response = await call('GET', '/pharmacy-admin/pharmacy', { token: replacement.token });
    check('new manager resolves exactly their assigned pharmacy', response.status === 200 && response.data.id === pharmacyA, JSON.stringify(response));

    const medicineResponse = await call('POST', '/medicines', {
      token: replacement.token,
      body: { name: `Assignment medicine ${tag}`, genericName: 'Assignment generic', strength: '1', category: 'test' },
    });
    check('new manager can use the pharmacy admin API', medicineResponse.status === 201, JSON.stringify(medicineResponse));
    if (medicineResponse.status === 201) {
      createdMedicines.push(medicineResponse.data.id);
      response = await call('PUT', `/pharmacy-admin/inventory/${medicineResponse.data.id}`, {
        token: replacement.token,
        body: { price: 12, quantity: 4 },
      });
      check('new manager can update the assigned pharmacy inventory', response.status === 200, JSON.stringify(response));
      response = await call('DELETE', `/pharmacy-admin/inventory/${medicineResponse.data.id}`, { token: managerB.token });
      check('another pharmacy manager cannot remove the first pharmacy inventory row', response.status === 404, JSON.stringify(response));
      const [[stock]] = await pool.query(
        'SELECT COUNT(*) AS rowsFound FROM pharmacy_medicines WHERE pharmacy_id = ? AND medicine_id = ?',
        [pharmacyA, medicineResponse.data.id],
      );
      check('failed cross-pharmacy removal leaves the owner inventory intact', stock.rowsFound === 1, JSON.stringify(stock));

      const patientOrder = await call('POST', '/orders', {
        token: managerA.token,
        body: { pharmacyId: pharmacyA, fulfillment: 'pickup', items: [{ medicineId: medicineResponse.data.id, quantity: 1 }] },
      });
      check('patient order is associated with the selected pharmacy', patientOrder.status === 201 && patientOrder.data.pharmacyId === pharmacyA, JSON.stringify(patientOrder));
      if (patientOrder.status === 201) {
        response = await call('GET', `/pharmacy-admin/orders/${patientOrder.data.id}`, { token: managerB.token });
        check('another manager cannot read the pharmacy order', response.status === 404, JSON.stringify(response));
        response = await call('GET', '/pharmacy-admin/orders', { token: managerB.token });
        check('another manager order list excludes the pharmacy order', response.status === 200 && response.data.every((order) => order.id !== patientOrder.data.id), JSON.stringify(response));
        const reportsA = await call('GET', '/pharmacy-admin/reports/summary', { token: replacement.token });
        const reportsB = await call('GET', '/pharmacy-admin/reports/summary', { token: managerB.token });
        check('pharmacy reports include only their assigned pharmacy orders', reportsA.status === 200 && reportsA.data.orders.total === 1 && reportsB.status === 200 && reportsB.data.orders.total === 0, JSON.stringify({ a: reportsA.data?.orders, b: reportsB.data?.orders }));
      }
    }

    response = await call('PATCH', `/platform-admin/users/${replacement.id}/role`, {
      token: platformToken,
      body: { role: 'platform_admin' },
    });
    check('role change removes manager assignment in the same operation', response.status === 200, JSON.stringify(response));
    const [[afterRoleChange]] = await pool.query(
      `SELECT p.admin_user_id AS managerId, u.role FROM pharmacies p JOIN users u ON u.id = ? WHERE p.id = ?`,
      [replacement.id, pharmacyA],
    );
    check('role change leaves no stale assignment', afterRoleChange.managerId === null && afterRoleChange.role === 'platform_admin', JSON.stringify(afterRoleChange));
    response = await call('GET', '/platform-admin/pharmacies', { token: replacement.token });
    check('promoted platform admin retains platform-wide pharmacy access', response.status === 200, JSON.stringify(response));

    response = await call('DELETE', `/platform-admin/pharmacies/${pharmacyB}/admin`, { token: platformToken });
    check('removing a manager is supported', response.status === 204, JSON.stringify(response));
    const [[removed]] = await pool.query('SELECT admin_user_id FROM pharmacies WHERE id = ?', [pharmacyB]);
    const [[demoted]] = await pool.query('SELECT role FROM users WHERE id = ?', [managerB.id]);
    check('removal clears assignment and demotes manager atomically', removed.admin_user_id === null && demoted.role === 'patient', JSON.stringify({ removed, demoted }));
    response = await call('GET', '/pharmacy-admin/pharmacy', { token: managerB.token });
    check('removed manager can no longer access pharmacy-admin endpoints', response.status === 403, JSON.stringify(response));

    console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
    process.exitCode = failures ? 1 : 0;
  } catch (error) {
    console.error(error);
    process.exitCode = 1;
  } finally {
    try {
      await cleanup();
    } catch (error) {
      console.error('Test cleanup failed:', error);
      process.exitCode = 1;
    }
    await pool.end();
  }
})();
