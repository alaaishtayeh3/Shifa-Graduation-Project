const pool = require('../config/db');

const REVIEWER_ROLES = ['pharmacy_admin', 'platform_admin'];

// A donation as the API shows it, or null. The photo itself is served by a separate route.
async function loadDonation(id) {
  const [rows] = await pool.query(
    `SELECT d.id, d.user_id AS userId, SUBSTRING_INDEX(u.name, ' ', 1) AS donorName,
            d.medicine_name AS medicineName, d.strength, d.form, d.quantity,
            DATE_FORMAT(d.expiry_date, '%Y-%m-%d') AS expiryDate,
            d.storage_conditions AS storageConditions, d.notes,
            d.approximate_area AS approximateArea, d.photo_file IS NOT NULL AS hasPhoto,
            d.status, d.review_note AS reviewNote, d.reviewed_at AS reviewedAt,
            d.created_at AS createdAt
       FROM donations d JOIN users u ON u.id = d.user_id
      WHERE d.id = ?`,
    [id],
  );
  return rows.length ? { ...rows[0], hasPhoto: !!rows[0].hasPhoto } : null;
}

module.exports = { loadDonation, REVIEWER_ROLES };
