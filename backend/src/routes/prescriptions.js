const { Router } = require('express');
const path = require('path');

const pool = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const { uploadDir } = require('../middleware/upload');

const router = Router();

// GET /api/prescriptions/:id/file
// Only the patient who uploaded it, the pharmacy admin of that order's pharmacy,
// or a platform admin can download a prescription.
router.get('/:id/file', requireAuth, async (req, res, next) => {
  try {
    const [rows] = await pool.query(
      `SELECT pr.file_name AS fileName, pr.mime_type AS mimeType,
              pr.user_id AS userId, ph.admin_user_id AS pharmacyAdminId
         FROM prescriptions pr
         JOIN orders o ON o.id = pr.order_id
         JOIN pharmacies ph ON ph.id = o.pharmacy_id
        WHERE pr.id = ?`,
      [req.params.id],
    );
    const rx = rows[0];
    const allowed =
      rx &&
      (req.user.role === 'platform_admin' ||
        rx.userId === req.user.id ||
        (req.user.role === 'pharmacy_admin' && rx.pharmacyAdminId === req.user.id));
    if (!allowed) return res.status(404).json({ error: 'Prescription not found' });

    res.type(rx.mimeType);
    res.sendFile(path.join(uploadDir, rx.fileName));
  } catch (err) {
    next(err);
  }
});

module.exports = router;
