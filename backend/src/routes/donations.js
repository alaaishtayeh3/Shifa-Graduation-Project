const path = require('path');
const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const { donationUpload, donationDir, discard } = require('../middleware/upload');
const { palestineNow, isValidDate } = require('../services/time');
const { loadDonation, REVIEWER_ROLES } = require('../services/donations');
const { loadSettings } = require('../services/settings');

const router = Router();

router.use(requireAuth);

// Reads a trimmed text field, or null when it is missing or empty.
function text(value, max) {
  return typeof value === 'string' && value.trim() ? value.trim().slice(0, max) : null;
}

// POST /api/donations
// JSON, or multipart/form-data when sending the package photo (field "photo", JPG or PNG, max 5 MB).
// { medicineName, strength, form, quantity, expiryDate, approximateArea, storageConditions?, notes? }
router.post('/', (req, res, next) => {
  donationUpload(req, res, async (uploadErr) => {
    if (uploadErr) return next(uploadErr);
    const fail = (status, error) => {
      discard(req.file);
      return res.status(status).json({ error });
    };
    try {
      if (!(await loadSettings()).donationsOpen) {
        return fail(409, 'The platform is not taking new donations now');
      }
      const b = req.body || {};
      const medicineName = text(b.medicineName, 160);
      const strength = text(b.strength, 100);
      const form = text(b.form, 40);
      const quantity = text(b.quantity, 60);
      const approximateArea = text(b.approximateArea, 120);
      if (!medicineName || !strength || !form || !quantity || !approximateArea) {
        return fail(400, 'medicineName, strength, form, quantity and approximateArea are required');
      }
      if (!isValidDate(b.expiryDate)) {
        return fail(400, 'expiryDate must look like 2026-01-31');
      }
      if (b.expiryDate < palestineNow().date) {
        return fail(400, 'This medicine has expired and cannot be donated');
      }

      const [r] = await pool.query(
        `INSERT INTO donations
           (user_id, medicine_name, strength, form, quantity, expiry_date, storage_conditions,
            notes, approximate_area, photo_file, photo_mime)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        [
          req.user.id,
          medicineName,
          strength,
          form,
          quantity,
          b.expiryDate,
          text(b.storageConditions, 255),
          text(b.notes, 500),
          approximateArea,
          req.file ? req.file.filename : null,
          req.file ? req.file.mimetype : null,
        ],
      );
      res.status(201).json(await loadDonation(r.insertId));
    } catch (err) {
      discard(req.file);
      next(err);
    }
  });
});

// GET /api/donations  -> my donations, newest first
router.get('/', async (req, res, next) => {
  try {
    const [rows] = await pool.query('SELECT id FROM donations WHERE user_id = ? ORDER BY id DESC', [
      req.user.id,
    ]);
    res.json(await Promise.all(rows.map((r) => loadDonation(r.id))));
  } catch (err) {
    next(err);
  }
});

// The donation if the caller owns it or reviews donations; otherwise answers 404.
async function visibleDonation(req, res) {
  const donation = await loadDonation(Number(req.params.id) || -1);
  const allowed =
    donation && (donation.userId === req.user.id || REVIEWER_ROLES.includes(req.user.role));
  if (!allowed) {
    res.status(404).json({ error: 'Donation not found' });
    return null;
  }
  return donation;
}

// GET /api/donations/:id
router.get('/:id', async (req, res, next) => {
  try {
    const donation = await visibleDonation(req, res);
    if (donation) res.json(donation);
  } catch (err) {
    next(err);
  }
});

// GET /api/donations/:id/photo
router.get('/:id/photo', async (req, res, next) => {
  try {
    const donation = await visibleDonation(req, res);
    if (!donation) return;
    if (!donation.hasPhoto) return res.status(404).json({ error: 'This donation has no photo' });
    const [[row]] = await pool.query('SELECT photo_file AS file, photo_mime AS mime FROM donations WHERE id = ?', [
      donation.id,
    ]);
    res.type(row.mime);
    res.sendFile(path.join(donationDir, row.file));
  } catch (err) {
    next(err);
  }
});

// DELETE /api/donations/:id  -> withdraw a donation that has not been looked at yet
router.delete('/:id', async (req, res, next) => {
  try {
    const donation = await loadDonation(Number(req.params.id) || -1);
    if (!donation || donation.userId !== req.user.id) {
      return res.status(404).json({ error: 'Donation not found' });
    }
    if (donation.status !== 'pending_review') {
      return res.status(409).json({ error: 'Only a donation waiting for review can be withdrawn' });
    }
    const [[row]] = await pool.query('SELECT photo_file AS file FROM donations WHERE id = ?', [donation.id]);
    await pool.query('DELETE FROM donations WHERE id = ?', [donation.id]);
    if (row.file) discard({ path: path.join(donationDir, row.file) });
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});

module.exports = router;
