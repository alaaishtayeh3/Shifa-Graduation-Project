const pool = require('../config/db');

// For each medicine id: how many active pharmacies have it in stock, and the lowest price.
// "In stock" means available, not past its expiry date and with a quantity left (or no
// quantity recorded), in a pharmacy that is not suspended. Medicines nobody stocks are
// missing from the result.
async function stockFor(medicineIds) {
  const result = new Map();
  if (!medicineIds.length) return result;
  const [rows] = await pool.query(
    `SELECT pm.medicine_id AS medicineId, COUNT(*) AS offers, MIN(pm.price) AS lowestPrice
       FROM pharmacy_medicines pm
       JOIN pharmacies p ON p.id = pm.pharmacy_id
      WHERE pm.medicine_id IN (?) AND p.suspended_at IS NULL AND pm.available
        AND (pm.expiry_date IS NULL OR pm.expiry_date >= CURDATE())
        AND (pm.quantity IS NULL OR pm.quantity > 0)
      GROUP BY pm.medicine_id`,
    [medicineIds],
  );
  for (const r of rows) {
    result.set(r.medicineId, {
      offers: Number(r.offers),
      lowestPrice: r.lowestPrice === null ? null : Number(r.lowestPrice),
    });
  }
  return result;
}

module.exports = { stockFor };
