// Adds the Nablus pharmacies listed on OpenStreetMap (sql/data/nablus-pharmacies.json).
// Only inserts: a pharmacy already stored at the same spot is left as it is.
// Usage: node sql/import-nablus.js
require('dotenv').config();
const pool = require('../src/config/db');
const { area, pharmacies } = require('./data/nablus-pharmacies.json');

// The only opening_hours values the data file keeps. Days: 0 = Sunday ... 6 = Saturday.
// Midnight closing is stored as 23:59 so "open now" keeps working in the evening.
const HOURS = {
  'Sa-Th 09:00-22:00': { days: [6, 0, 1, 2, 3, 4], opens: '09:00', closes: '22:00' },
  'Sa-Th 10:00-00:00': { days: [6, 0, 1, 2, 3, 4], opens: '10:00', closes: '23:59' },
  'Mo-Su 09:00-00:00': { days: [0, 1, 2, 3, 4, 5, 6], opens: '09:00', closes: '23:59' },
};

async function main() {
  let added = 0;
  for (const p of pharmacies) {
    const [existing] = await pool.query(
      `SELECT id FROM pharmacies
        WHERE ABS(latitude - ?) < 0.00001 AND ABS(longitude - ?) < 0.00001`,
      [p.latitude, p.longitude],
    );
    if (existing.length) continue;

    const [result] = await pool.query(
      `INSERT INTO pharmacies (name, area, address, phone, latitude, longitude)
       VALUES (?, ?, ?, ?, ?, ?)`,
      [p.name, area, p.address, p.phone, p.latitude, p.longitude],
    );
    added += 1;

    const schedule = HOURS[p.openingHours];
    if (!schedule) continue;
    for (let day = 0; day < 7; day += 1) {
      const open = schedule.days.includes(day);
      await pool.query(
        `INSERT INTO pharmacy_hours (pharmacy_id, day_of_week, opens, closes, is_closed)
         VALUES (?, ?, ?, ?, ?)`,
        [result.insertId, day, open ? schedule.opens : null, open ? schedule.closes : null, !open],
      );
    }
  }
  console.log(`added ${added} pharmacies, ${pharmacies.length - added} were already there`);
}

main()
  .catch((err) => {
    console.error(err.message);
    process.exitCode = 1;
  })
  .finally(() => pool.end());
