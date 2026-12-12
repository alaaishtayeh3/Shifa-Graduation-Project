// Platform administrator: announcements and guidance videos.
const { Router } = require('express');

const pool = require('../../config/db');
const { record } = require('../../services/audit');
const { handle, text, positiveId } = require('../../services/http');

const router = Router();

const AUDIENCES = ['all', 'patients', 'pharmacies'];

router.get('/announcements', handle(async (req, res) => {
  const [rows] = await pool.query(
    `SELECT id, audience, title, body, created_at AS createdAt
       FROM announcements ORDER BY id DESC LIMIT 100`,
  );
  res.json(rows);
}));

// POST /announcements  { audience, title, body }
router.post('/announcements', handle(async (req, res) => {
  const audience = req.body?.audience;
  const title = text(req.body?.title, 80);
  const body = text(req.body?.body, 300);
  if (!AUDIENCES.includes(audience) || !title || !body) {
    return res.status(400).json({ error: `title, body and audience (${AUDIENCES.join(', ')}) are required` });
  }
  const [r] = await pool.query(
    'INSERT INTO announcements (audience, title, body, created_by) VALUES (?, ?, ?, ?)',
    [audience, title, body, req.user.id],
  );
  await record(req, { category: 'content', action: 'announcement_sent', target: title });
  res.status(201).json({ id: r.insertId, audience, title, body, createdAt: new Date() });
}));

router.delete('/announcements/:id', handle(async (req, res) => {
  const [rows] = await pool.query('SELECT title FROM announcements WHERE id = ?', [positiveId(req.params.id) || 0]);
  if (!rows.length) return res.status(404).json({ error: 'Announcement not found' });
  await pool.query('DELETE FROM announcements WHERE id = ?', [req.params.id]);
  await record(req, { category: 'content', action: 'announcement_deleted', target: rows[0].title, deletion: true });
  res.status(204).end();
}));

// Only web links: anything else (javascript:, file:) must never reach patients.
function webLink(value) {
  const link = text(value, 2048);
  if (!link) return null;
  try {
    const url = new URL(link);
    return url.protocol === 'https:' || url.protocol === 'http:' ? link : null;
  } catch {
    return null;
  }
}

// POST /videos  { titleArabic, titleEnglish, url }
router.post('/videos', handle(async (req, res) => {
  const titleArabic = text(req.body?.titleArabic, 160);
  const titleEnglish = text(req.body?.titleEnglish, 160);
  const url = webLink(req.body?.url);
  if (!titleArabic || !titleEnglish || !url) {
    return res.status(400).json({ error: 'titleArabic, titleEnglish and a web link are required' });
  }
  const [r] = await pool.query(
    'INSERT INTO videos (title_ar, title_en, url) VALUES (?, ?, ?)',
    [titleArabic, titleEnglish, url],
  );
  await record(req, { category: 'content', action: 'video_added', target: titleArabic });
  res.status(201).json({ id: r.insertId, titleArabic, titleEnglish, url });
}));

router.delete('/videos/:id', handle(async (req, res) => {
  const [rows] = await pool.query('SELECT title_ar AS title FROM videos WHERE id = ?', [positiveId(req.params.id) || 0]);
  if (!rows.length) return res.status(404).json({ error: 'Video not found' });
  await pool.query('DELETE FROM videos WHERE id = ?', [req.params.id]);
  await record(req, { category: 'content', action: 'video_deleted', target: rows[0].title, deletion: true });
  res.status(204).end();
}));

module.exports = router;
