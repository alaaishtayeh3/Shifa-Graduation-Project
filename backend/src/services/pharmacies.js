const pool = require('../config/db');

const { palestineNow, toMinutes } = require('./time');

function hhmm(time) {
  return time ? String(time).slice(0, 5) : null;
}

// true / false, or null when the pharmacy has not published any hours.
function isOpenNow(hours, date) {
  if (!hours.length) return null;
  const { day, minutes } = palestineNow(date);
  const today = hours.find((h) => h.day === day);
  if (!today || today.closed) return false;
  return minutes >= toMinutes(today.opens) && minutes < toMinutes(today.closes);
}

async function loadHours(pharmacyId) {
  const [rows] = await pool.query(
    `SELECT day_of_week AS day, opens, closes, is_closed AS closed
       FROM pharmacy_hours WHERE pharmacy_id = ? ORDER BY day_of_week`,
    [pharmacyId],
  );
  return rows.map((r) => ({
    day: r.day,
    closed: !!r.closed,
    opens: r.closed ? null : hhmm(r.opens),
    closes: r.closed ? null : hhmm(r.closes),
  }));
}

async function loadZones(pharmacyId) {
  const [rows] = await pool.query(
    'SELECT area, fee FROM delivery_zones WHERE pharmacy_id = ? ORDER BY area',
    [pharmacyId],
  );
  return rows.map((r) => ({ area: r.area, fee: Number(r.fee) }));
}

function shape(row) {
  return {
    id: row.id,
    name: row.name,
    area: row.area,
    address: row.address,
    phone: row.phone,
    latitude: row.latitude === null ? null : Number(row.latitude),
    longitude: row.longitude === null ? null : Number(row.longitude),
    deliveryAvailable: !!row.delivery_available,
    averageRating: row.averageRating === null ? null : Number(row.averageRating),
    ratingCount: Number(row.ratingCount),
    services: row.services ? row.services.split(',') : [],
    suspended: !!row.suspended_at,
  };
}

const COLUMNS = `id, name, area, address, phone, latitude, longitude, delivery_available, suspended_at,
  (SELECT GROUP_CONCAT(s.service ORDER BY s.service) FROM pharmacy_services s
    WHERE s.pharmacy_id = pharmacies.id) AS services,
  (SELECT ROUND(AVG(r.stars), 1) FROM ratings r WHERE r.pharmacy_id = pharmacies.id) AS averageRating,
  (SELECT COUNT(*) FROM ratings r WHERE r.pharmacy_id = pharmacies.id) AS ratingCount`;

// Full public profile: details, weekly hours, whether it is open right now, delivery zones.
// A suspended pharmacy is only returned to its own manager.
async function loadPharmacy(pharmacyId, { includeSuspended = false } = {}) {
  const [rows] = await pool.query(
    `SELECT ${COLUMNS} FROM pharmacies WHERE id = ? AND (? OR suspended_at IS NULL)`,
    [pharmacyId, includeSuspended],
  );
  if (!rows.length) return null;
  const [hours, deliveryZones] = await Promise.all([
    loadHours(pharmacyId),
    loadZones(pharmacyId),
  ]);
  return { ...shape(rows[0]), openNow: isOpenNow(hours), hours, deliveryZones };
}

module.exports = { loadPharmacy, loadHours, shape, isOpenNow, COLUMNS };
