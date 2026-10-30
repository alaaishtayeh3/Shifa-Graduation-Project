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

// Fictional contact details, hours and delivery zones for the three sample pharmacies.
// Only fills pharmacies that have no address yet, so it never overwrites real data.
const pharmacyDetails = {
  'صيدلية الأمل (تجريبية)': {
    address: 'شارع الإرسال، رام الله',
    phone: '02-000-0001',
    latitude: 31.9038,
    longitude: 35.2034,
    zones: [['رام الله', 5], ['البيرة', 8]],
  },
  'صيدلية الشفاء (تجريبية)': {
    address: 'شارع القدس، البيرة',
    phone: '02-000-0002',
    latitude: 31.91,
    longitude: 35.215,
    zones: [['البيرة', 5], ['رام الله', 8]],
  },
  'صيدلية الندى (تجريبية)': {
    address: 'وسط البلد، نابلس',
    phone: '09-000-0003',
    latitude: 32.2211,
    longitude: 35.2544,
    zones: [],
  },
};

async function seedPharmacyDetails() {
  const [rows] = await pool.query('SELECT id, name FROM pharmacies WHERE address IS NULL');
  for (const { id, name } of rows) {
    const d = pharmacyDetails[name];
    if (!d) continue;
    await pool.query(
      `UPDATE pharmacies SET address = ?, phone = ?, latitude = ?, longitude = ?,
              delivery_available = ? WHERE id = ?`,
      [d.address, d.phone, d.latitude, d.longitude, d.zones.length > 0, id],
    );
    // Sunday-Thursday 08:30-21:00, Friday closed, Saturday 10:00-18:00.
    const hours = [0, 1, 2, 3, 4].map((day) => [id, day, '08:30', '21:00', false]);
    hours.push([id, 5, null, null, true], [id, 6, '10:00', '18:00', false]);
    for (const h of hours) {
      await pool.query(
        `INSERT IGNORE INTO pharmacy_hours (pharmacy_id, day_of_week, opens, closes, is_closed)
         VALUES (?, ?, ?, ?, ?)`,
        h,
      );
    }
    for (const [area, fee] of d.zones) {
      await pool.query('INSERT IGNORE INTO delivery_zones (pharmacy_id, area, fee) VALUES (?, ?, ?)', [
        id,
        area,
        fee,
      ]);
    }
    console.log(`added details for ${name}`);
  }
}

async function main() {
  const [[{ count }]] = await pool.query('SELECT COUNT(*) AS count FROM medicines');
  if (count > 0) {
    console.log('medicines table is not empty, skipping medicines and offers');
    await seedPharmacyDetails();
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

  await seedPharmacyDetails();
  console.log('seeded sample medicines, pharmacies and offers');
}

main()
  .catch((err) => {
    console.error(err.message);
    process.exitCode = 1;
  })
  .finally(() => pool.end());
