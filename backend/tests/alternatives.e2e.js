// Medicine alternatives: same ingredient first, in-stock and cheapest first, nothing invented.
const path = require('path');
const ROOT = path.resolve(__dirname, '..');
require('dotenv').config({ path: path.join(ROOT, '.env') });
const pool = require('../src/config/db');

const BASE = process.env.TEST_API_URL || 'http://localhost:3000/api';
const tag = Math.floor(Math.random() * 1e9);
let failures = 0;
let total = 0;
const medicineIds = [];
let pharmacyId = null;

function check(name, ok, extra = '') {
  total++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${ok ? '' : `  -> ${extra}`}`);
  if (!ok) failures++;
}

async function get(route) {
  const response = await fetch(`${BASE}${route}`);
  return { status: response.status, data: await response.json().catch(() => null) };
}

async function medicine(name, generic, strength, category, rx = false) {
  const [r] = await pool.query(
    'INSERT INTO medicines (name, generic_name, strength, category, requires_prescription) VALUES (?, ?, ?, ?, ?)',
    [`${name} ${tag}`, generic, strength, category, rx],
  );
  medicineIds.push(r.insertId);
  return r.insertId;
}

(async () => {
  const generic = `Paracetamol${tag}`;
  const category = `Pain${tag}`;
  const [ph] = await pool.query('INSERT INTO pharmacies (name, area) VALUES (?, ?)', [`Alt Pharmacy ${tag}`, 'Test']);
  pharmacyId = ph.insertId;

  const base = await medicine('Panadol', generic, '500 mg', category);
  const cheap = await medicine('Acamol', ` ${generic.toUpperCase()} `, '500 mg', category);
  const dear = await medicine('Brand X', generic, '1 g', category, true);
  const missing = await medicine('Out of stock', generic, '250 mg', category);
  const similar = await medicine('Ibuprofen Plus', `Ibuprofen${tag}`, '400 mg', category);
  const unrelated = await medicine('Vitamin', `Ascorbic${tag}`, '500 mg', `Vitamins${tag}`);

  const stock = (id, price, quantity) =>
    pool.query(
      'INSERT INTO pharmacy_medicines (pharmacy_id, medicine_id, price, available, quantity) VALUES (?, ?, ?, TRUE, ?)',
      [pharmacyId, id, price, quantity === undefined ? null : quantity],
    );
  await stock(cheap, 8);
  await stock(dear, 15);
  await stock(similar, 12);
  await stock(missing, 5, 0); // counted in stock as zero units: not available

  let response = await get(`/medicines/${base}/alternatives`);
  const ids = (list) => list.map((m) => m.id);
  check('unknown medicine gives 404', (await get('/medicines/999999999/alternatives')).status === 404);
  check('the medicine itself is described', response.status === 200 && response.data.medicine.id === base && response.data.medicine.genericName === generic, JSON.stringify(response.data?.medicine));
  check('same ingredient ignores case and spaces', ids(response.data.sameIngredient).includes(cheap), JSON.stringify(ids(response.data.sameIngredient)));
  check('the medicine is never its own alternative', !ids(response.data.sameIngredient).includes(base) && !ids(response.data.sameCategory).includes(base));
  check('in-stock products come first, cheapest first', JSON.stringify(ids(response.data.sameIngredient)) === JSON.stringify([cheap, dear, missing]), JSON.stringify(ids(response.data.sameIngredient)));
  const cheapRow = response.data.sameIngredient[0];
  check('price and stock count come from real stock', cheapRow.lowestPrice === 8 && cheapRow.availableOffers === 1, JSON.stringify(cheapRow));
  const missingRow = response.data.sameIngredient[2];
  check('a product nobody has says so', missingRow.availableOffers === 0 && missingRow.lowestPrice === null, JSON.stringify(missingRow));
  check('prescription need is passed on', response.data.sameIngredient[1].requiresPrescription === true && cheapRow.requiresPrescription === false);
  check('other ingredients in the category are listed separately', JSON.stringify(ids(response.data.sameCategory)) === JSON.stringify([similar]), JSON.stringify(ids(response.data.sameCategory)));
  check('a different category is never suggested', !ids(response.data.sameCategory).includes(unrelated) && !ids(response.data.sameIngredient).includes(unrelated));

  response = await get(`/medicines/${unrelated}/alternatives`);
  check('a medicine with no relatives gets empty lists', response.status === 200 && !response.data.sameIngredient.length && !response.data.sameCategory.length, JSON.stringify(response.data));

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((err) => {
    console.error(err);
    process.exitCode = 1;
  })
  .finally(async () => {
    if (medicineIds.length) await pool.query('DELETE FROM medicines WHERE id IN (?)', [medicineIds]);
    if (pharmacyId) await pool.query('DELETE FROM pharmacies WHERE id = ?', [pharmacyId]);
    await pool.end();
  });
