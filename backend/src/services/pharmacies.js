const pool = require('../config/db');

const TIME_ZONE = 'Asia/Hebron';
const WEEKDAYS = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

function hhmm(time) {
  return time ? String(time).slice(0, 5) : null;
}

function toMinutes(time) {
  const [h, m] = time.split(':').map(Number);
  return h * 60 + m;
}

// Current day (0 = Sunday) and minutes since midnight in Palestine.
function nowInPalestine(date = new Date()) {
  const parts = new Intl.DateTimeFormat('en-GB', {
    timeZone: TIME_ZONE,
    weekday: 'short',
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
  }).formatToParts(date);
  const get = (type) => parts.find((p) => p.type === type).value;
  return {
    day: WEEKDAYS.indexOf(get('weekday')),
    minutes: Number(get('hour')) * 60 + Number(get('minute')),
  };
}

// true / false, or null when the pharmacy has not published any hours.
function isOpenNow(hours, date) {
  if (!hours.length) return null;
  const { day, minutes } = nowInPalestine(date);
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
  };
}

const COLUMNS = 'id, name, area, address, phone, latitude, longitude, delivery_available';

// Full public profile: details, weekly hours, whether it is open right now, delivery zones.
async function loadPharmacy(pharmacyId) {
  const [rows] = await pool.query(`SELECT ${COLUMNS} FROM pharmacies WHERE id = ?`, [pharmacyId]);
  if (!rows.length) return null;
  const [hours, deliveryZones] = await Promise.all([
    loadHours(pharmacyId),
    loadZones(pharmacyId),
  ]);
  return { ...shape(rows[0]), openNow: isOpenNow(hours), hours, deliveryZones };
}

module.exports = { loadPharmacy, loadHours, shape, isOpenNow, COLUMNS };
