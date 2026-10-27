// Loads the same fictional sample data the Flutter app previews with.
// Usage: npm run seed   (does nothing if medicines already exist)
require('dotenv').config();
const pool = require('../src/config/db');

const medicines = [
  ['باراسيتامول', 'Paracetamol', '500 ملغ · 20 قرص', 'مسكنات', false],
  ['فيتامين C', 'Vitamin C', '1000 ملغ · 10 أقراص فوارة', 'فيتامينات', false],
  ['أموكسيسيلين', 'Amoxicillin', '500 ملغ · 12 كبسولة', 'مضادات حيوية', true],
];

const pharmacies = [
  ['صيدلية الأمل (تجريبية)', 'رام الله'],
  ['صيدلية الشفاء (تجريبية)', 'البيرة'],
  ['صيدلية الندى (تجريبية)', 'نابلس'],
];

// [medicineIndex, pharmacyIndex, price, available]
const offers = [
  [0, 0, 8.5, true],
  [0, 1, 9.0, true],
  [0, 2, 8.0, false],
  [1, 0, 14.0, true],
  [1, 1, 13.5, true],
  [2, 2, 22.0, true],
  [2, 0, 23.5, false],
];

async function main() {
  const [[{ count }]] = await pool.query('SELECT COUNT(*) AS count FROM medicines');
  if (count > 0) {
    console.log('medicines table is not empty, skipping seed');
    return;
  }

  const medicineIds = [];
  for (const m of medicines) {
    const [r] = await pool.query(
      'INSERT INTO medicines (name, generic_name, strength, category, requires_prescription) VALUES (?, ?, ?, ?, ?)',
      m,
    );
    medicineIds.push(r.insertId);
  }

  const pharmacyIds = [];
  for (const p of pharmacies) {
    const [r] = await pool.query('INSERT INTO pharmacies (name, area) VALUES (?, ?)', p);
    pharmacyIds.push(r.insertId);
  }

  for (const [mi, pi, price, available] of offers) {
    await pool.query(
      'INSERT INTO pharmacy_medicines (pharmacy_id, medicine_id, price, available) VALUES (?, ?, ?, ?)',
      [pharmacyIds[pi], medicineIds[mi], price, available],
    );
  }

  console.log('seeded sample medicines, pharmacies and offers');
}

main()
  .catch((err) => {
    console.error(err.message);
    process.exitCode = 1;
  })
  .finally(() => pool.end());
