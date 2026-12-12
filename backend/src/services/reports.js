const pool = require('../config/db');
const { palestineNow, addDays, isValidDate, daysBetween } = require('./time');

const ORDER_STATUSES = [
  'awaiting_prescription',
  'pending',
  'confirmed',
  'preparing',
  'ready',
  'out_for_delivery',
  'completed',
  'rejected',
  'cancelled',
];
const DONATION_STATUSES = ['pending_review', 'under_review', 'preliminarily_accepted', 'rejected'];
const ROLES = ['patient', 'pharmacy_admin', 'platform_admin'];
const MAX_DAYS = 366;

const money = (n) => Math.round(Number(n || 0) * 100) / 100;

// { from, to } inclusive, as YYYY-MM-DD (default: the last 30 days), or { error }.
// `end` is the first day after the range, for `created_at < end` comparisons.
function parseRange(query) {
  const to = query.to === undefined ? palestineNow().date : query.to;
  if (!isValidDate(to) || (query.from !== undefined && !isValidDate(query.from))) {
    return { error: 'from and to must look like 2026-01-31' };
  }
  const from = query.from === undefined ? addDays(to, -29) : query.from;
  if (from > to) return { error: 'from cannot be after to' };
  if (daysBetween(from, to) + 1 > MAX_DAYS) {
    return { error: `The range can be at most ${MAX_DAYS} days` };
  }
  return { from, to, end: addDays(to, 1) };
}

// Counts and money for orders in the range. pharmacyId null = the whole platform.
async function summary({ from, to, end }, pharmacyId) {
  const [byStatus] = await pool.query(
    `SELECT status, COUNT(*) AS count, COALESCE(SUM(total), 0) AS total,
            COALESCE(SUM(delivery_fee), 0) AS deliveryFees
       FROM orders
      WHERE created_at >= ? AND created_at < ? AND (? IS NULL OR pharmacy_id = ?)
      GROUP BY status`,
    [from, end, pharmacyId, pharmacyId],
  );
  const orders = Object.fromEntries(ORDER_STATUSES.map((s) => [s, 0]));
  let totalOrders = 0;
  let revenue = 0;
  let deliveryFees = 0;
  for (const row of byStatus) {
    orders[row.status] = Number(row.count);
    totalOrders += Number(row.count);
    if (row.status === 'completed') {
      revenue = Number(row.total);
      deliveryFees = Number(row.deliveryFees);
    }
  }
  const completed = orders.completed;
  const lost = orders.cancelled + orders.rejected;

  const [byFulfillment] = await pool.query(
    `SELECT fulfillment, COUNT(*) AS count, COALESCE(SUM(total), 0) AS revenue
       FROM orders
      WHERE status = 'completed' AND created_at >= ? AND created_at < ?
        AND (? IS NULL OR pharmacy_id = ?)
      GROUP BY fulfillment`,
    [from, end, pharmacyId, pharmacyId],
  );
  const fulfillment = { pickup: { orders: 0, revenue: 0 }, delivery: { orders: 0, revenue: 0 } };
  for (const row of byFulfillment) {
    fulfillment[row.fulfillment] = { orders: Number(row.count), revenue: money(row.revenue) };
  }

  const [[ratings]] = await pool.query(
    `SELECT COUNT(*) AS count, ROUND(AVG(stars), 1) AS average FROM ratings
      WHERE created_at >= ? AND created_at < ? AND (? IS NULL OR pharmacy_id = ?)`,
    [from, end, pharmacyId, pharmacyId],
  );
  const [reviewed] = await pool.query(
    `SELECT pr.status, COUNT(*) AS count
       FROM prescriptions pr JOIN orders o ON o.id = pr.order_id
      WHERE pr.reviewed_at >= ? AND pr.reviewed_at < ? AND pr.status <> 'pending'
        AND (? IS NULL OR o.pharmacy_id = ?)
      GROUP BY pr.status`,
    [from, end, pharmacyId, pharmacyId],
  );
  const prescriptions = { approved: 0, rejected: 0 };
  for (const row of reviewed) prescriptions[row.status] = Number(row.count);

  return {
    range: { from, to },
    orders: { total: totalOrders, byStatus: orders },
    revenue: money(revenue),
    itemsRevenue: money(revenue - deliveryFees),
    deliveryFees: money(deliveryFees),
    averageOrderValue: completed ? money(revenue / completed) : 0,
    cancellationRate: totalOrders ? Math.round((lost / totalOrders) * 1000) / 1000 : 0,
    completedByFulfillment: fulfillment,
    ratings: { count: Number(ratings.count), average: ratings.average === null ? null : Number(ratings.average) },
    prescriptionsReviewed: prescriptions,
  };
}

// One row per day of the range (days without orders are zeros).
// Orders are counted on the day they were placed.
async function salesByDay({ from, to, end }, pharmacyId) {
  const [rows] = await pool.query(
    `SELECT DATE_FORMAT(created_at, '%Y-%m-%d') AS date, COUNT(*) AS orders,
            SUM(status = 'completed') AS completed,
            COALESCE(SUM(CASE WHEN status = 'completed' THEN total END), 0) AS revenue
       FROM orders
      WHERE created_at >= ? AND created_at < ? AND (? IS NULL OR pharmacy_id = ?)
      GROUP BY date`,
    [from, end, pharmacyId, pharmacyId],
  );
  const byDate = new Map(rows.map((r) => [r.date, r]));
  const days = [];
  for (let date = from; date <= to; date = addDays(date, 1)) {
    const r = byDate.get(date);
    days.push({
      date,
      orders: r ? Number(r.orders) : 0,
      completed: r ? Number(r.completed) : 0,
      revenue: r ? money(r.revenue) : 0,
    });
  }
  return days;
}

// Best sellers among completed orders.
async function topMedicines({ from, end }, pharmacyId, limit) {
  const [rows] = await pool.query(
    `SELECT m.id AS medicineId, m.name, m.strength, SUM(oi.quantity) AS units,
            SUM(oi.quantity * oi.unit_price) AS revenue, COUNT(DISTINCT o.id) AS orders
       FROM order_items oi
       JOIN orders o ON o.id = oi.order_id
       JOIN medicines m ON m.id = oi.medicine_id
      WHERE o.status = 'completed' AND o.created_at >= ? AND o.created_at < ?
        AND (? IS NULL OR o.pharmacy_id = ?)
      GROUP BY m.id, m.name, m.strength
      ORDER BY units DESC, revenue DESC, m.name
      LIMIT ?`,
    [from, end, pharmacyId, pharmacyId, limit],
  );
  return rows.map((r) => ({
    medicineId: r.medicineId,
    name: r.name,
    strength: r.strength,
    units: Number(r.units),
    revenue: money(r.revenue),
    orders: Number(r.orders),
  }));
}

// Every pharmacy ranked by revenue from completed orders (pharmacies with no sales included).
async function topPharmacies({ from, end }, limit) {
  const [rows] = await pool.query(
    `SELECT p.id AS pharmacyId, p.name, p.area,
            COUNT(o.id) AS completedOrders, COALESCE(SUM(o.total), 0) AS revenue,
            (SELECT ROUND(AVG(r.stars), 1) FROM ratings r
              WHERE r.pharmacy_id = p.id AND r.created_at >= ? AND r.created_at < ?) AS averageRating,
            (SELECT COUNT(*) FROM ratings r
              WHERE r.pharmacy_id = p.id AND r.created_at >= ? AND r.created_at < ?) AS ratingCount
       FROM pharmacies p
       LEFT JOIN orders o ON o.pharmacy_id = p.id AND o.status = 'completed'
                          AND o.created_at >= ? AND o.created_at < ?
      GROUP BY p.id, p.name, p.area
      ORDER BY revenue DESC, completedOrders DESC, p.name
      LIMIT ?`,
    [from, end, from, end, from, end, limit],
  );
  return rows.map((r) => ({
    pharmacyId: r.pharmacyId,
    name: r.name,
    area: r.area,
    completedOrders: Number(r.completedOrders),
    revenue: money(r.revenue),
    averageRating: r.averageRating === null ? null : Number(r.averageRating),
    ratingCount: Number(r.ratingCount),
  }));
}

// Platform-wide numbers that do not belong to one pharmacy.
async function platformOverview({ from, end }) {
  const [roles] = await pool.query('SELECT role, COUNT(*) AS count FROM users WHERE deleted_at IS NULL GROUP BY role');
  const usersByRole = Object.fromEntries(ROLES.map((r) => [r, 0]));
  let totalUsers = 0;
  for (const row of roles) {
    usersByRole[row.role] = Number(row.count);
    totalUsers += Number(row.count);
  }
  const [[counts]] = await pool.query(
    `SELECT (SELECT COUNT(*) FROM users WHERE deleted_at IS NULL AND created_at >= ? AND created_at < ?) AS newUsers,
            (SELECT COUNT(*) FROM pharmacies) AS pharmacies,
            (SELECT COUNT(DISTINCT pharmacy_id) FROM orders
              WHERE status = 'completed' AND created_at >= ? AND created_at < ?) AS activePharmacies,
            (SELECT COUNT(*) FROM medicines) AS medicines`,
    [from, end, from, end],
  );
  const [donationRows] = await pool.query(
    `SELECT status, COUNT(*) AS count FROM donations
      WHERE created_at >= ? AND created_at < ? GROUP BY status`,
    [from, end],
  );
  const donations = Object.fromEntries(DONATION_STATUSES.map((s) => [s, 0]));
  for (const row of donationRows) donations[row.status] = Number(row.count);

  return {
    users: { total: totalUsers, new: Number(counts.newUsers), byRole: usersByRole },
    pharmacies: { total: Number(counts.pharmacies), withCompletedOrders: Number(counts.activePharmacies) },
    medicinesInCatalog: Number(counts.medicines),
    donations: { submitted: Object.values(donations).reduce((a, b) => a + b, 0), byStatus: donations },
  };
}

// CSV text for spreadsheets. Starts with a BOM so Excel reads Arabic correctly, and
// neutralises cells that a spreadsheet would run as a formula.
function toCsv(rows, columns) {
  const cell = (value) => {
    if (value === null || value === undefined) return '';
    let s = String(value);
    if (typeof value === 'string' && /^[=+\-@\t\r]/.test(s)) s = `'${s}`;
    return /[",\n\r]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
  };
  const lines = [columns.join(',')];
  for (const row of rows) lines.push(columns.map((c) => cell(row[c])).join(','));
  return `﻿${lines.join('\r\n')}\r\n`;
}

module.exports = { parseRange, summary, salesByDay, topMedicines, topPharmacies, platformOverview, toCsv };
