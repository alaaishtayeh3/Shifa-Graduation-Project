const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth, requireRole } = require('../middleware/auth');
const { record } = require('../services/audit');
const { loadDonation, REVIEWER_ROLES } = require('../services/donations');
const { awardPoints } = require('../services/rewards');

// Pharmacy admins and platform admins review donations. A donation is not tied to one
// pharmacy, so every reviewer sees the same queue.
const router = Router();

router.use(requireAuth, requireRole(...REVIEWER_ROLES));

const STATUSES = ['pending_review', 'under_review', 'preliminarily_accepted', 'rejected'];

const NEXT = {
  pending_review: ['under_review', 'rejected'],
  under_review: ['preliminarily_accepted', 'rejected'],
};

// GET /api/donation-review?status=pending_review   (oldest first, so nothing gets forgotten)
router.get('/', async (req, res, next) => {
  try {
    const { status } = req.query;
    if (status && !STATUSES.includes(status)) {
      return res.status(400).json({ error: `status must be one of: ${STATUSES.join(', ')}` });
    }
    const [rows] = await pool.query(
      'SELECT id FROM donations WHERE (? IS NULL OR status = ?) ORDER BY id',
      [status || null, status || null],
    );
    res.json(await Promise.all(rows.map((r) => loadDonation(r.id))));
  } catch (err) {
    next(err);
  }
});

// PATCH /api/donation-review/:id  { status: 'under_review'|'preliminarily_accepted'|'rejected', note? }
// pending_review -> under_review | rejected,  under_review -> preliminarily_accepted | rejected.
// A rejection needs a reason. "Preliminarily accepted" is not a final handover: the pharmacy
// still checks the medicine in person.
router.patch('/:id', async (req, res, next) => {
  try {
    const donation = await loadDonation(Number(req.params.id) || -1);
    if (!donation) return res.status(404).json({ error: 'Donation not found' });

    const { status, note } = req.body || {};
    const allowed = NEXT[donation.status] || [];
    if (!allowed.includes(status)) {
      return res.status(409).json({
        error: `Cannot move a donation from ${donation.status} to ${status}`,
        allowed,
      });
    }
    if (status === 'rejected' && !(typeof note === 'string' && note.trim())) {
      return res.status(400).json({ error: 'Please give a reason when rejecting a donation' });
    }

    await pool.query(
      `UPDATE donations SET status = ?, review_note = ?, reviewed_by = ?, reviewed_at = NOW()
        WHERE id = ?`,
      [status, typeof note === 'string' && note.trim() ? note.trim().slice(0, 500) : null, req.user.id, donation.id],
    );
    if (status === 'preliminarily_accepted') {
      await awardPoints(donation.userId, 'donation_accepted', donation.id);
    }
    if (req.user.role === 'platform_admin') {
      await record(req, { category: 'support', action: `donation_${status}`, target: donation.medicineName });
    }
    res.json(await loadDonation(donation.id));
  } catch (err) {
    next(err);
  }
});

module.exports = router;
