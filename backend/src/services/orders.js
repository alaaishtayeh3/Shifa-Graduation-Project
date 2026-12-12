const pool = require('../config/db');

// Order with its items and prescriptions, or null.
async function loadOrder(orderId) {
  const [orders] = await pool.query(
    `SELECT o.id, o.user_id AS userId, u.name AS customerName,
            o.pharmacy_id AS pharmacyId, p.name AS pharmacyName,
            o.fulfillment, o.delivery_address AS deliveryAddress,
            o.delivery_area AS deliveryArea, o.delivery_fee AS deliveryFee, o.status,
            o.total, o.notes, o.cancel_reason AS cancelReason, o.created_at AS createdAt, o.updated_at AS updatedAt
       FROM orders o
       JOIN users u ON u.id = o.user_id
       JOIN pharmacies p ON p.id = o.pharmacy_id
      WHERE o.id = ?`,
    [orderId],
  );
  if (!orders.length) return null;

  const [items] = await pool.query(
    `SELECT oi.medicine_id AS medicineId, m.name, m.strength, oi.quantity,
            oi.unit_price AS unitPrice, m.requires_prescription AS requiresPrescription
       FROM order_items oi JOIN medicines m ON m.id = oi.medicine_id
      WHERE oi.order_id = ? ORDER BY oi.id`,
    [orderId],
  );
  const [prescriptions] = await pool.query(
    `SELECT id, original_name AS originalName, mime_type AS mimeType, status,
            review_note AS reviewNote, created_at AS createdAt, reviewed_at AS reviewedAt
       FROM prescriptions WHERE order_id = ? ORDER BY id`,
    [orderId],
  );

  const [ratings] = await pool.query(
    `SELECT id, stars, comment, created_at AS createdAt, updated_at AS updatedAt
       FROM ratings WHERE order_id = ?`,
    [orderId],
  );

  const order = orders[0];
  return {
    ...order,
    rating: ratings[0] || null,
    total: Number(order.total),
    deliveryFee: Number(order.deliveryFee),
    items: items.map((i) => ({
      ...i,
      unitPrice: Number(i.unitPrice),
      requiresPrescription: !!i.requiresPrescription,
    })),
    prescriptions,
  };
}

// Counted stock is taken when the pharmacy confirms an order and given back if the
// order is then rejected or cancelled. Medicines without a quantity are not counted.
// `direction` is -1 to take and 1 to give back. Returns the first item there is not
// enough of, or null. Call inside a transaction.
async function moveStock(conn, order, direction) {
  for (const item of order.items) {
    const [rows] = await conn.query(
      'SELECT quantity FROM pharmacy_medicines WHERE pharmacy_id = ? AND medicine_id = ? FOR UPDATE',
      [order.pharmacyId, item.medicineId],
    );
    const quantity = rows.length ? rows[0].quantity : null;
    if (quantity === null) continue;

    const left = quantity + direction * item.quantity;
    if (left < 0) return { name: item.name, quantity, needed: item.quantity };
    // Running out makes the medicine unavailable; restocking makes it available again.
    await conn.query(
      `UPDATE pharmacy_medicines SET quantity = ?, available = ?
        WHERE pharmacy_id = ? AND medicine_id = ?`,
      [left, left > 0, order.pharmacyId, item.medicineId],
    );
  }
  return null;
}

module.exports = { loadOrder, moveStock };
