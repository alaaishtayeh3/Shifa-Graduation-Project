// Platform administrator: editing pharmacies and the shared medicine catalog.
const { Router } = require('express');

const pool = require('../../config/db');
const { record } = require('../../services/audit');
const { handle, text, positiveId } = require('../../services/http');

const router = Router();

// PUT /pharmacies/:id  { name, area, address?, phone? }
router.put('/pharmacies/:id', handle(async (req, res) => {
  const id = positiveId(req.params.id);
  const name = text(req.body?.name, 160);
  const area = text(req.body?.area, 120);
  if (!id || !name || !area) return res.status(400).json({ error: 'name and area are required' });
  const address = text(req.body?.address, 255);
  const phone = text(req.body?.phone, 30);
  const [r] = await pool.query(
    'UPDATE pharmacies SET name = ?, area = ?, address = ?, phone = ? WHERE id = ?',
    [name, area, address, phone, id],
  );
  if (!r.affectedRows) return res.status(404).json({ error: 'Pharmacy not found' });
  await record(req, { category: 'pharmacies', action: 'pharmacy_edited', target: name });
  res.json({ id, name, area, address, phone });
}));

// PATCH /pharmacies/:id/suspension  { suspended }
// A suspended pharmacy is hidden from patients and takes no new orders.
router.patch('/pharmacies/:id/suspension', handle(async (req, res) => {
  const id = positiveId(req.params.id);
  const suspended = req.body?.suspended;
  if (!id || typeof suspended !== 'boolean') {
    return res.status(400).json({ error: 'suspended must be true or false' });
  }
  const [rows] = await pool.query('SELECT name FROM pharmacies WHERE id = ?', [id]);
  if (!rows.length) return res.status(404).json({ error: 'Pharmacy not found' });
  await pool.query(`UPDATE pharmacies SET suspended_at = ${suspended ? 'NOW()' : 'NULL'} WHERE id = ?`, [id]);
  await record(req, {
    category: 'pharmacies',
    action: suspended ? 'pharmacy_suspended' : 'pharmacy_restored',
    target: rows[0].name,
  });
  res.json({ id, suspended });
}));

// PUT /medicines/:id  { name, genericName, strength, category, requiresPrescription }
router.put('/medicines/:id', handle(async (req, res) => {
  const id = positiveId(req.params.id);
  const name = text(req.body?.name, 160);
  const genericName = text(req.body?.genericName, 160);
  const strength = text(req.body?.strength, 160);
  const category = text(req.body?.category, 80);
  const requiresPrescription = req.body?.requiresPrescription;
  if (!id || !name || !genericName || !strength || !category || typeof requiresPrescription !== 'boolean') {
    return res.status(400).json({ error: 'name, genericName, strength, category and requiresPrescription are required' });
  }
  const [r] = await pool.query(
    `UPDATE medicines SET name = ?, generic_name = ?, strength = ?, category = ?, requires_prescription = ?
      WHERE id = ?`,
    [name, genericName, strength, category, requiresPrescription, id],
  );
  if (!r.affectedRows) return res.status(404).json({ error: 'Medicine not found' });
  await record(req, { category: 'catalog', action: 'medicine_edited', target: `${name} ${strength}` });
  res.json({ id, name, genericName, strength, category, requiresPrescription });
}));

// DELETE /medicines/:id  (refused once the medicine appears in an order)
router.delete('/medicines/:id', handle(async (req, res) => {
  const id = positiveId(req.params.id);
  if (!id) return res.status(400).json({ error: 'Invalid medicine id' });
  const [rows] = await pool.query('SELECT name, strength FROM medicines WHERE id = ?', [id]);
  if (!rows.length) return res.status(404).json({ error: 'Medicine not found' });
  try {
    await pool.query('DELETE FROM medicines WHERE id = ?', [id]);
  } catch (err) {
    if (err.code === 'ER_ROW_IS_REFERENCED_2') {
      return res.status(409).json({ error: 'This medicine appears in past orders and cannot be deleted' });
    }
    throw err;
  }
  await record(req, {
    category: 'catalog',
    action: 'medicine_deleted',
    target: `${rows[0].name} ${rows[0].strength}`,
    deletion: true,
  });
  res.status(204).end();
}));

module.exports = router;
