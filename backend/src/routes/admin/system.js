// Platform administrator: the activity log and platform-wide rules.
const { Router } = require('express');

const pool = require('../../config/db');
const { record } = require('../../services/audit');
const { handle } = require('../../services/http');
const { DEFAULTS, loadSettings } = require('../../services/settings');

const router = Router();

// GET /audit-log?filter=all|accounts|pharmacies|deletions
router.get('/audit-log', handle(async (req, res) => {
  const filter = req.query.filter || 'all';
  const where = {
    all: '1 = 1',
    accounts: "category = 'accounts'",
    pharmacies: "category = 'pharmacies'",
    deletions: 'is_deletion',
  }[filter];
  if (!where) return res.status(400).json({ error: 'filter must be all, accounts, pharmacies or deletions' });
  const [rows] = await pool.query(
    `SELECT id, actor_name AS actorName, category, action, target, created_at AS createdAt
       FROM audit_log WHERE ${where} ORDER BY id DESC LIMIT 300`,
  );
  res.json(rows);
}));

// PUT /settings  { acceptApplications?, deliveryEnabled?, donationsOpen?, maintenanceMode? }
router.put('/settings', handle(async (req, res) => {
  const changes = Object.entries(req.body || {});
  if (!changes.length || changes.some(([name, value]) => !(name in DEFAULTS) || typeof value !== 'boolean')) {
    return res.status(400).json({ error: `send true or false for: ${Object.keys(DEFAULTS).join(', ')}` });
  }
  for (const [name, value] of changes) {
    await pool.query(
      'INSERT INTO platform_settings (name, value) VALUES (?, ?) ON DUPLICATE KEY UPDATE value = VALUES(value)',
      [name, value],
    );
    await record(req, { category: 'settings', action: value ? 'setting_on' : 'setting_off', target: name });
  }
  res.json(await loadSettings());
}));

module.exports = router;
