// Home medicine box (expiry status, ownership, alerts) and "tell me when it is available".
// Run with the other suites on a throwaway database (see tests/run-all.js).
const path = require('path');
const ROOT = path.resolve(__dirname, '..');
require('dotenv').config({ path: path.join(ROOT, '.env') });
const pool = require('../src/config/db');
const { palestineNow, addDays } = require('../src/services/time');

const BASE = process.env.TEST_API_URL || 'http://localhost:3000/api';
const tag = Math.floor(Math.random() * 1e9);
let failures = 0;
let total = 0;
const users = [];
const medicineIds = [];
const pharmacyIds = [];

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
    // A 204 response has no body.
  }
  return { status: response.status, data };
}

async function register(label) {
  const email = `${label}${tag}@test.local`;
  const response = await call('POST', '/auth/register', { body: { name: label, email, password: 'password123' } });
  if (response.status !== 201) throw new Error(`Could not create account: ${JSON.stringify(response)}`);
  users.push(email);
  return { ...response.data.user, token: response.data.token };
}

async function medicine(name) {
  const [r] = await pool.query(
    'INSERT INTO medicines (name, generic_name, strength, category) VALUES (?, ?, ?, ?)',
    [`${name} ${tag}`, `Generic${tag}`, '500 mg', `Cat${tag}`],
  );
  medicineIds.push(r.insertId);
  return r.insertId;
}

(async () => {
  const today = palestineNow().date;
  const owner = await register('boxowner');
  const other = await register('boxother');

  // ---- the box ----------------------------------------------------------------------
  let response = await call('GET', '/home-medicines');
  check('the box needs a signed-in user', response.status === 401, JSON.stringify(response));

  response = await call('GET', '/home-medicines', { token: owner.token });
  check('a new box is empty', response.status === 200 && response.data.items.length === 0 && response.data.summary.total === 0, JSON.stringify(response));

  for (const [label, body] of [
    ['no name', { name: ' ', expiryDate: addDays(today, 100) }],
    ['a name that is too long', { name: 'x'.repeat(161), expiryDate: addDays(today, 100) }],
    ['no date', { name: 'Panadol' }],
    ['a badly written date', { name: 'Panadol', expiryDate: '31/12/2027' }],
    ['a date that does not exist', { name: 'Panadol', expiryDate: '2027-02-31' }],
    ['a date thirty years ahead', { name: 'Panadol', expiryDate: addDays(today, 365 * 30) }],
    ['a date twenty years back', { name: 'Panadol', expiryDate: addDays(today, -365 * 20) }],
    ['notes that are not text', { name: 'Panadol', expiryDate: addDays(today, 100), notes: 5 }],
  ]) {
    response = await call('POST', '/home-medicines', { token: owner.token, body });
    check(`${label} is rejected`, response.status === 400, JSON.stringify(response));
  }

  const add = async (name, days, extra = {}) =>
    (await call('POST', '/home-medicines', { token: owner.token, body: { name, expiryDate: addDays(today, days), ...extra } })).data;

  const fine = await add('Panadol', 200, { strength: '500 mg', quantity: '1 box', notes: '  kitchen  ' });
  const soon = await add('Augmentin', 20);
  const edge = await add('Edge of the window', 30);
  const justOk = await add('Just outside the window', 31);
  const today0 = await add('Expires today', 0);
  const gone = await add('Old syrup', -10);

  check('a good medicine is "ok" and can be donated', fine.status === 'ok' && fine.daysLeft === 200 && fine.donatable === true, JSON.stringify(fine));
  check('text is trimmed and optional fields are kept', fine.notes === 'kitchen' && fine.strength === '500 mg' && fine.quantity === '1 box', JSON.stringify(fine));
  check('within 30 days it is "soon"', soon.status === 'soon' && soon.daysLeft === 20, JSON.stringify(soon));
  check('day 30 is still "soon", day 31 is "ok"', edge.status === 'soon' && justOk.status === 'ok', JSON.stringify([edge, justOk]));
  check('expiring today is "soon", not expired', today0.status === 'soon' && today0.daysLeft === 0, JSON.stringify(today0));
  check('past its date it is expired and cannot be donated', gone.status === 'expired' && gone.daysLeft === -10 && gone.donatable === false, JSON.stringify(gone));

  response = await call('GET', '/home-medicines', { token: owner.token });
  const names = response.data.items.map((i) => i.name);
  check('the list is ordered by expiry date', JSON.stringify(names) === JSON.stringify(['Old syrup', 'Expires today', 'Augmentin', 'Edge of the window', 'Just outside the window', 'Panadol']), JSON.stringify(names));
  check('the summary counts expired and soon', response.data.summary.total === 6 && response.data.summary.expired === 1 && response.data.summary.soon === 3, JSON.stringify(response.data.summary));

  response = await call('GET', '/home-medicines', { token: other.token });
  check("another account sees an empty box", response.data.items.length === 0, JSON.stringify(response.data));
  for (const [method, body] of [['PUT', { name: 'Hacked', expiryDate: addDays(today, 50) }], ['DELETE']]) {
    response = await call(method, `/home-medicines/${fine.id}`, { token: other.token, body });
    check(`another account cannot ${method} my medicine`, response.status === 404, JSON.stringify(response));
  }

  response = await call('PUT', `/home-medicines/${gone.id}`, { token: owner.token, body: { name: 'Old syrup (new bottle)', expiryDate: addDays(today, 365) } });
  check('editing the date renews the status', response.status === 200 && response.data.status === 'ok' && response.data.name === 'Old syrup (new bottle)', JSON.stringify(response));
  response = await call('PUT', `/home-medicines/${gone.id}`, { token: owner.token, body: { name: '', expiryDate: addDays(today, 365) } });
  check('an edit is validated like a new one', response.status === 400, JSON.stringify(response));

  // ---- alerts from the box ----------------------------------------------------------
  await call('PUT', `/home-medicines/${gone.id}`, { token: owner.token, body: { name: 'Old syrup', expiryDate: addDays(today, -10) } });
  response = await call('GET', '/alerts', { token: owner.token });
  const boxAlerts = response.data.filter((a) => a.homeMedicineId);
  check('alerts cover expired and soon-to-expire medicines only', boxAlerts.length === 4, JSON.stringify(boxAlerts));
  check('an expired medicine is urgent and comes first', response.data[0].type === 'medicine_expired' && response.data[0].severity === 'urgent' && response.data[0].medicineName === 'Old syrup', JSON.stringify(response.data[0]));
  const soonAlert = boxAlerts.find((a) => a.homeMedicineId === soon.id);
  check('a soon alert says how many days are left', soonAlert?.type === 'medicine_expiring' && soonAlert.severity === 'warning' && soonAlert.daysLeft === 20, JSON.stringify(soonAlert));
  check('a good medicine raises no alert', !boxAlerts.some((a) => a.homeMedicineId === fine.id || a.homeMedicineId === justOk.id));
  response = await call('GET', '/alerts', { token: other.token });
  check("alerts are per person", response.status === 200 && response.data.length === 0, JSON.stringify(response.data));

  response = await call('DELETE', `/home-medicines/${soon.id}`, { token: owner.token });
  check('a medicine can be removed', response.status === 204, JSON.stringify(response));
  response = await call('GET', '/alerts', { token: owner.token });
  check('and its alert goes with it', !response.data.some((a) => a.homeMedicineId === soon.id), JSON.stringify(response.data));

  // A limit keeps one account from filling the table.
  await pool.query(
    `INSERT INTO home_medicines (user_id, name, expiry_date)
     SELECT ?, CONCAT('Filler ', seq), DATE_ADD(CURDATE(), INTERVAL 400 DAY)
       FROM (SELECT 1 AS seq UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9 UNION SELECT 10) s`,
    [owner.id],
  );
  const [[{ n }]] = await pool.query('SELECT COUNT(*) AS n FROM home_medicines WHERE user_id = ?', [owner.id]);
  await pool.query(
    `INSERT INTO home_medicines (user_id, name, expiry_date) SELECT ?, 'Bulk', DATE_ADD(CURDATE(), INTERVAL 500 DAY)
       FROM information_schema.columns LIMIT ?`,
    [owner.id, 100 - n],
  );
  response = await call('POST', '/home-medicines', { token: owner.token, body: { name: 'One too many', expiryDate: addDays(today, 100) } });
  check('there is a limit of 100 medicines', response.status === 409, JSON.stringify(response));

  // ---- "tell me when it is available" ------------------------------------------------
  // A pharmacy holds one row per medicine, so each kind of stock gets its own pharmacy.
  const pharmacy = async () => {
    const [ph] = await pool.query('INSERT INTO pharmacies (name, area) VALUES (?, ?)', [`Watch Pharmacy ${tag}-${pharmacyIds.length}`, 'Test']);
    pharmacyIds.push(ph.insertId);
    return ph.insertId;
  };
  const wanted = await medicine('Wanted');
  const stocked = await medicine('Stocked');
  const stock = async (id, price, { available = true, quantity = null, expiry = null } = {}) => {
    const pharmacyId = await pharmacy();
    await pool.query(
      'INSERT INTO pharmacy_medicines (pharmacy_id, medicine_id, price, available, quantity, expiry_date) VALUES (?, ?, ?, ?, ?, ?)',
      [pharmacyId, id, price, available, quantity, expiry],
    );
  };

  response = await call('GET', `/watches/${wanted}`);
  check('watching needs a signed-in user', response.status === 401, JSON.stringify(response));
  response = await call('PUT', '/watches/999999999', { token: owner.token });
  check('a medicine that does not exist cannot be watched', response.status === 404, JSON.stringify(response));
  response = await call('GET', `/watches/${wanted}`, { token: owner.token });
  check('not watching at first', response.status === 200 && response.data.watching === false, JSON.stringify(response));

  response = await call('PUT', `/watches/${wanted}`, { token: owner.token });
  check('watching a medicine works', response.status === 200 && response.data.watching === true, JSON.stringify(response));
  response = await call('PUT', `/watches/${wanted}`, { token: owner.token });
  check('and is safe to repeat', response.status === 200, JSON.stringify(response));
  await call('PUT', `/watches/${stocked}`, { token: owner.token });
  response = await call('GET', `/watches/${wanted}`, { token: owner.token });
  check('the state is remembered', response.data.watching === true, JSON.stringify(response));
  response = await call('GET', `/watches/${wanted}`, { token: other.token });
  check('and is private to the person', response.data.watching === false, JSON.stringify(response));

  response = await call('GET', '/watches', { token: owner.token });
  check('nothing is available yet', response.status === 200 && response.data.length === 2 && response.data.every((w) => w.available === false && w.lowestPrice === null), JSON.stringify(response.data));
  response = await call('GET', '/alerts', { token: owner.token });
  check('so there is no availability alert', !response.data.some((a) => a.type === 'medicine_available'), JSON.stringify(response.data));

  // Stock that does not count: unavailable, expired, quantity zero, suspended pharmacy.
  await stock(wanted, 9, { available: false });
  await stock(wanted, 9, { expiry: addDays(today, -1) });
  await stock(wanted, 9, { quantity: 0 });
  response = await call('GET', '/watches', { token: owner.token });
  check('unavailable, expired or empty stock does not count', response.data.find((w) => w.medicineId === wanted).available === false, JSON.stringify(response.data));

  await stock(stocked, 12);
  await stock(stocked, 7, { quantity: 5, expiry: addDays(today, 300) });
  response = await call('GET', '/watches', { token: owner.token });
  const stockedRow = response.data.find((w) => w.medicineId === stocked);
  check('real stock makes it available, with the offer count and lowest price', stockedRow.available === true && stockedRow.availableOffers === 2 && stockedRow.lowestPrice === 7, JSON.stringify(stockedRow));

  response = await call('GET', '/alerts', { token: owner.token });
  const available = response.data.filter((a) => a.type === 'medicine_available');
  check('an alert appears for the one that is in stock', available.length === 1 && available[0].medicineId === stocked && available[0].severity === 'info' && available[0].lowestPrice === 7 && available[0].availableOffers === 2, JSON.stringify(available));
  response = await call('GET', '/alerts', { token: other.token });
  check('and only for the person who asked', !response.data.some((a) => a.type === 'medicine_available'), JSON.stringify(response.data));

  const stockedPharmacies = pharmacyIds.slice(-2);
  await pool.query('UPDATE pharmacies SET suspended_at = NOW() WHERE id IN (?)', [stockedPharmacies]);
  response = await call('GET', '/alerts', { token: owner.token });
  check('a suspended pharmacy no longer counts', !response.data.some((a) => a.type === 'medicine_available'), JSON.stringify(response.data));
  await pool.query('UPDATE pharmacies SET suspended_at = NULL WHERE id IN (?)', [stockedPharmacies]);

  response = await call('DELETE', `/watches/${stocked}`, { token: owner.token });
  check('stopping the watch works', response.status === 204, JSON.stringify(response));
  response = await call('DELETE', `/watches/${stocked}`, { token: owner.token });
  check('and is safe to repeat', response.status === 204, JSON.stringify(response));
  response = await call('GET', '/alerts', { token: owner.token });
  check('its alert is gone', !response.data.some((a) => a.type === 'medicine_available'), JSON.stringify(response.data));

  // A limit keeps one account from filling the table.
  const many = [];
  for (let i = 0; i < 50; i++) many.push(await medicine(`Many ${i}`));
  for (const id of many) await call('PUT', `/watches/${id}`, { token: other.token });
  const [[{ w }]] = await pool.query('SELECT COUNT(*) AS w FROM medicine_watches WHERE user_id = ?', [other.id]);
  response = await call('PUT', `/watches/${wanted}`, { token: other.token });
  check('there is a limit of 50 watched medicines', w === 50 && response.status === 409, JSON.stringify({ w, response }));
  response = await call('PUT', `/watches/${many[0]}`, { token: other.token });
  check('repeating one that is already watched still works at the limit', response.status === 200, JSON.stringify(response));

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((err) => {
    console.error(err);
    process.exitCode = 1;
  })
  .finally(async () => {
    if (users.length) await pool.query('DELETE FROM users WHERE email IN (?)', [users]);
    if (medicineIds.length) await pool.query('DELETE FROM medicines WHERE id IN (?)', [medicineIds]);
    if (pharmacyIds.length) await pool.query('DELETE FROM pharmacies WHERE id IN (?)', [pharmacyIds]);
    await pool.end();
  });
