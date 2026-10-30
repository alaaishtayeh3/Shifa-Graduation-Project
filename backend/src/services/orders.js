const pool = require('../config/db');

// Order with its items and prescriptions, or null.
async function loadOrder(orderId) {
  const [orders] = await pool.query(
    `SELECT o.id, o.user_id AS userId, u.name AS customerName,
            o.pharmacy_id AS pharmacyId, p.name AS pharmacyName,
            o.fulfillment, o.delivery_address AS deliveryAddress,
            o.delivery_area AS deliveryArea, o.delivery_fee AS deliveryFee, o.status,
            o.total, o.notes, o.created_at AS createdAt, o.updated_at AS updatedAt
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

module.exports = { loadOrder };
