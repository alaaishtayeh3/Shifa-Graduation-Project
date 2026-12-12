// Platform administrator: pharmacy applications and patients' complaints.
const { Router } = require('express');

const pool = require('../../config/db');
const { record } = require('../../services/audit');
const { handle, text, positiveId, transaction } = require('../../services/http');

const router = Router();

const APPLICATION_STATUSES = ['pending', 'approved', 'rejected'];

// GET /applications?status=
router.get('/applications', handle(async (req, res) => {
  const status = req.query.status || '';
  if (status && !APPLICATION_STATUSES.includes(status)) {
    return res.status(400).json({ error: `status must be one of: ${APPLICATION_STATUSES.join(', ')}` });
  }
  const [rows] = await pool.query(
    `SELECT a.id, a.pharmacy_name AS pharmacyName, a.area, a.address, a.phone,
            a.license_number AS licenseNumber, a.status, a.review_note AS reviewNote,
            a.created_at AS createdAt, u.name AS applicantName, u.email AS applicantEmail
       FROM pharmacy_applications a JOIN users u ON u.id = a.user_id
      WHERE ? = '' OR a.status = ?
      ORDER BY a.id DESC`,
    [status, status],
  );
  res.json(rows);
}));

// PATCH /applications/:id  { decision: 'approved' | 'rejected', note? }
router.patch('/applications/:id', handle(async (req, res) => {
  const decision = req.body?.decision;
  const note = text(req.body?.note, 500);
  if (!['approved', 'rejected'].includes(decision)) {
    return res.status(400).json({ error: "decision must be 'approved' or 'rejected'" });
  }
  if (decision === 'rejected' && !note) {
    return res.status(400).json({ error: 'Please give a reason when rejecting an application' });
  }
  await transaction(pool, res, async (conn) => {
    const [rows] = await conn.query(
      'SELECT * FROM pharmacy_applications WHERE id = ? FOR UPDATE',
      [positiveId(req.params.id) || 0],
    );
    const application = rows[0];
    if (!application) return [404, { error: 'Application not found' }];
    if (application.status !== 'pending') return [409, { error: 'This application was already decided' }];

    let pharmacyId = null;
    if (decision === 'approved') {
      const [users] = await conn.query(
        'SELECT role, suspended_at, deleted_at FROM users WHERE id = ? FOR UPDATE',
        [application.user_id],
      );
      const user = users[0];
      if (!user || user.role !== 'patient' || user.suspended_at || user.deleted_at) {
        return [409, { error: 'The applicant can no longer become a pharmacy manager' }];
      }
      const [created] = await conn.query(
        `INSERT INTO pharmacies (name, area, address, phone, license_number, admin_user_id)
         VALUES (?, ?, ?, ?, ?, ?)`,
        [application.pharmacy_name, application.area, application.address, application.phone,
          application.license_number, application.user_id],
      );
      pharmacyId = created.insertId;
      await conn.query("UPDATE users SET role = 'pharmacy_admin' WHERE id = ?", [application.user_id]);
    }
    await conn.query(
      `UPDATE pharmacy_applications
          SET status = ?, review_note = ?, reviewed_by = ?, reviewed_at = NOW(), pharmacy_id = ?
        WHERE id = ?`,
      [decision, note, req.user.id, pharmacyId, application.id],
    );
    await record(req, {
      category: 'pharmacies',
      action: decision === 'approved' ? 'application_approved' : 'application_rejected',
      target: application.pharmacy_name,
    }, conn);
    return [200, { id: application.id, status: decision, pharmacyId }];
  });
}));

const COMPLAINT_STATUSES = ['open', 'in_progress', 'closed'];
const PRIORITIES = ['low', 'normal', 'high'];

const COMPLAINTS = `
  SELECT c.id, c.subject, c.body, c.priority, c.status, c.reply, c.order_id AS orderId,
         c.created_at AS createdAt, u.name AS fromName, u.email AS fromEmail,
         p.name AS pharmacyName, h.name AS handlerName
    FROM complaints c
    JOIN users u ON u.id = c.user_id
    LEFT JOIN pharmacies p ON p.id = c.pharmacy_id
    LEFT JOIN users h ON h.id = c.handled_by`;

// GET /complaints?status=
router.get('/complaints', handle(async (req, res) => {
  const status = req.query.status || '';
  if (status && !COMPLAINT_STATUSES.includes(status)) {
    return res.status(400).json({ error: `status must be one of: ${COMPLAINT_STATUSES.join(', ')}` });
  }
  const [rows] = await pool.query(
    `${COMPLAINTS} WHERE ? = '' OR c.status = ?
     ORDER BY FIELD(c.priority, 'high', 'normal', 'low'), c.id DESC`,
    [status, status],
  );
  res.json(rows);
}));

// PATCH /complaints/:id  { status?, priority?, reply? }
router.patch('/complaints/:id', handle(async (req, res) => {
  const id = positiveId(req.params.id) || 0;
  const { status, priority } = req.body || {};
  const reply = text(req.body?.reply, 1000);
  if (status !== undefined && !COMPLAINT_STATUSES.includes(status)) {
    return res.status(400).json({ error: `status must be one of: ${COMPLAINT_STATUSES.join(', ')}` });
  }
  if (priority !== undefined && !PRIORITIES.includes(priority)) {
    return res.status(400).json({ error: `priority must be one of: ${PRIORITIES.join(', ')}` });
  }
  const [found] = await pool.query('SELECT subject FROM complaints WHERE id = ?', [id]);
  if (!found.length) return res.status(404).json({ error: 'Complaint not found' });
  await pool.query(
    `UPDATE complaints SET status = COALESCE(?, status), priority = COALESCE(?, priority),
            reply = COALESCE(?, reply), handled_by = ? WHERE id = ?`,
    [status ?? null, priority ?? null, reply, req.user.id, id],
  );
  await record(req, { category: 'support', action: 'complaint_updated', target: found[0].subject });
  const [rows] = await pool.query(`${COMPLAINTS} WHERE c.id = ?`, [id]);
  res.json(rows[0]);
}));

module.exports = router;
