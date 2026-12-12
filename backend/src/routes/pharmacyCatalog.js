// The pharmacy manager's services and health and beauty products. Mounted under
// /pharmacy-admin, which has already found the manager's pharmacy.
const { Router } = require('express');

const pool = require('../config/db');
const { SERVICES, PRODUCT_CATEGORIES } = require('../services/catalog');
const { handle, text, positiveId, transaction } = require('../services/http');

const router = Router();

router.get('/services', handle(async (req, res) => {
  const [rows] = await pool.query('SELECT service FROM pharmacy_services WHERE pharmacy_id = ?', [req.pharmacy.id]);
  res.json({ services: rows.map((r) => r.service) });
}));

// PUT /services  { services: [...] }  replaces the whole list
router.put('/services', handle(async (req, res) => {
  const services = req.body?.services;
  if (!Array.isArray(services) || services.some((s) => !SERVICES.includes(s))) {
    return res.status(400).json({ error: `services must be a list of: ${SERVICES.join(', ')}` });
  }
  const chosen = [...new Set(services)];
  await transaction(pool, res, async (conn) => {
    await conn.query('DELETE FROM pharmacy_services WHERE pharmacy_id = ?', [req.pharmacy.id]);
    for (const service of chosen) {
      await conn.query('INSERT INTO pharmacy_services (pharmacy_id, service) VALUES (?, ?)', [req.pharmacy.id, service]);
    }
    return [200, { services: chosen }];
  });
}));

const PRODUCTS = 'SELECT id, name, category, price, available FROM pharmacy_products';
const shape = (r) => ({ ...r, price: Number(r.price), available: !!r.available });

router.get('/products', handle(async (req, res) => {
  const [rows] = await pool.query(`${PRODUCTS} WHERE pharmacy_id = ? ORDER BY name`, [req.pharmacy.id]);
  res.json(rows.map(shape));
}));

// The checked fields of a product, or null.
function product(body) {
  const name = text(body?.name, 160);
  const category = body?.category;
  const price = body?.price;
  const available = body?.available ?? true;
  const valid = name && PRODUCT_CATEGORIES.includes(category) && typeof price === 'number' &&
    price > 0 && price <= 100000 && typeof available === 'boolean';
  return valid ? [name, category, price.toFixed(2), available] : null;
}

const PRODUCT_ERROR = `name, category (${PRODUCT_CATEGORIES.join(', ')}) and a price above zero are required`;

async function send(res, status, pharmacyId, id) {
  const [rows] = await pool.query(`${PRODUCTS} WHERE id = ? AND pharmacy_id = ?`, [id, pharmacyId]);
  if (!rows.length) return res.status(404).json({ error: 'Product not found' });
  return res.status(status).json(shape(rows[0]));
}

router.post('/products', handle(async (req, res) => {
  const values = product(req.body);
  if (!values) return res.status(400).json({ error: PRODUCT_ERROR });
  const [r] = await pool.query(
    'INSERT INTO pharmacy_products (name, category, price, available, pharmacy_id) VALUES (?, ?, ?, ?, ?)',
    [...values, req.pharmacy.id],
  );
  await send(res, 201, req.pharmacy.id, r.insertId);
}));

router.put('/products/:id', handle(async (req, res) => {
  const values = product(req.body);
  if (!values) return res.status(400).json({ error: PRODUCT_ERROR });
  const id = positiveId(req.params.id) || 0;
  await pool.query(
    'UPDATE pharmacy_products SET name = ?, category = ?, price = ?, available = ? WHERE id = ? AND pharmacy_id = ?',
    [...values, id, req.pharmacy.id],
  );
  await send(res, 200, req.pharmacy.id, id);
}));

router.delete('/products/:id', handle(async (req, res) => {
  const [r] = await pool.query(
    'DELETE FROM pharmacy_products WHERE id = ? AND pharmacy_id = ?',
    [positiveId(req.params.id) || 0, req.pharmacy.id],
  );
  if (!r.affectedRows) return res.status(404).json({ error: 'Product not found' });
  res.status(204).end();
}));

module.exports = router;
