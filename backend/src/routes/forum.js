const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth, requireRole, optionalAuth } = require('../middleware/auth');
const moderation = require('../services/forumModeration');
const rateLimit = require('../middleware/rateLimit');
const assistant = require('../services/healthAssistant');
const audit = require('../services/audit');
const forum = require('../services/forum');

const router = Router();

const PAGE_SIZE = 20;
const isStaff = (user) => !!user && ['pharmacy_admin', 'platform_admin'].includes(user.role);
const isAdmin = (user) => !!user && user.role === 'platform_admin';

// A post as the app shows it. `viewerId` adds whether this reader liked it.
const POST_SELECT = `
  p.id, p.title, p.body, p.category, p.video_url AS videoUrl, p.status,
  p.review_note AS reviewNote, p.created_at AS createdAt, p.user_id AS userId,
  u.name AS authorName, (u.deleted_at IS NOT NULL) AS authorDeleted,
  u.role AS authorRole,
  (SELECT COUNT(*) FROM forum_likes l WHERE l.post_id = p.id) AS likeCount,
  (SELECT COUNT(*) FROM forum_comments c WHERE c.post_id = p.id AND c.status = 'visible') AS commentCount,
  EXISTS(SELECT 1 FROM forum_likes l WHERE l.post_id = p.id AND l.user_id = ?) AS likedByMe`;

function postRow(r, viewerId) {
  return {
    id: r.id,
    title: r.title,
    body: r.body,
    category: r.category,
    videoUrl: r.videoUrl,
    status: r.status,
    reviewNote: r.reviewNote,
    createdAt: r.createdAt,
    author: {
      name: r.authorDeleted ? null : r.authorName,
      // Pharmacy managers and administrators get a badge, since their posts are not held back.
      verified: ['pharmacy_admin', 'platform_admin'].includes(r.authorRole),
    },
    likeCount: Number(r.likeCount),
    commentCount: Number(r.commentCount),
    likedByMe: !!r.likedByMe,
    mine: !!viewerId && r.userId === viewerId,
  };
}

async function findPost(id) {
  const [rows] = await pool.query('SELECT id, user_id AS userId, status, title FROM forum_posts WHERE id = ?', [
    Number(id) || 0,
  ]);
  return rows[0] || null;
}

async function postsToday(table, userId) {
  const [[{ n }]] = await pool.query(
    `SELECT COUNT(*) AS n FROM ${table} WHERE user_id = ? AND created_at >= NOW() - INTERVAL 1 DAY`,
    [userId],
  );
  return n;
}

// GET /api/forum/categories
router.get('/categories', (req, res) => res.json(forum.CATEGORIES));

// GET /api/forum/posts?category=&before=  - published posts, newest first.
router.get('/posts', optionalAuth, async (req, res, next) => {
  try {
    const { category } = req.query;
    if (category && !forum.CATEGORIES.includes(category)) {
      return res.status(400).json({ error: 'Unknown category' });
    }
    const before = Number(req.query.before) || 0;
    const [rows] = await pool.query(
      `SELECT ${POST_SELECT}
         FROM forum_posts p JOIN users u ON u.id = p.user_id
        WHERE p.status = 'published' AND (? IS NULL OR p.category = ?) AND (? = 0 OR p.id < ?)
        ORDER BY p.id DESC LIMIT ?`,
      [req.user?.id ?? 0, category || null, category || null, before, before, PAGE_SIZE + 1],
    );
    const page = rows.slice(0, PAGE_SIZE).map((r) => postRow(r, req.user?.id));
    res.json({ posts: page, hasMore: rows.length > PAGE_SIZE });
  } catch (err) {
    next(err);
  }
});

// GET /api/forum/my-posts - my own posts in every state, so a pending one can be followed.
router.get('/my-posts', requireAuth, async (req, res, next) => {
  try {
    const [rows] = await pool.query(
      `SELECT ${POST_SELECT} FROM forum_posts p JOIN users u ON u.id = p.user_id
        WHERE p.user_id = ? AND p.status <> 'removed' ORDER BY p.id DESC LIMIT 100`,
      [req.user.id, req.user.id],
    );
    res.json(rows.map((r) => postRow(r, req.user.id)));
  } catch (err) {
    next(err);
  }
});

// GET /api/forum/posts/:id - a published post (its author and administrators see any state).
router.get('/posts/:id', optionalAuth, async (req, res, next) => {
  try {
    const [rows] = await pool.query(
      `SELECT ${POST_SELECT}
         FROM forum_posts p JOIN users u ON u.id = p.user_id WHERE p.id = ?`,
      [req.user?.id ?? 0, Number(req.params.id) || 0],
    );
    const row = rows[0];
    const allowed =
      row && (row.status === 'published' || (req.user && (row.userId === req.user.id || isAdmin(req.user))));
    if (!allowed || (row.status === 'removed' && !isAdmin(req.user))) {
      return res.status(404).json({ error: 'Post not found' });
    }
    res.json(postRow(row, req.user?.id));
  } catch (err) {
    next(err);
  }
});

// POST /api/forum/posts { title, body, category?, videoUrl? }
router.post('/posts', requireAuth, async (req, res, next) => {
  try {
    const { error, values } = forum.validatePost(req.body);
    if (error) return res.status(400).json({ error });
    if ((await postsToday('forum_posts', req.user.id)) >= forum.POSTS_PER_DAY) {
      return res.status(429).json({ error: `You can post ${forum.POSTS_PER_DAY} times a day` });
    }
    const status = isStaff(req.user) ? 'published' : 'pending';
    const [result] = await pool.query(
      `INSERT INTO forum_posts (user_id, category, title, body, video_url, status) VALUES (?, ?, ?, ?, ?, ?)`,
      [req.user.id, values.category, values.title, values.body, values.videoUrl, status],
    );
    res.status(201).json({ id: result.insertId, status });
  } catch (err) {
    next(err);
  }
});

// DELETE /api/forum/posts/:id - the author or an administrator removes it.
router.delete('/posts/:id', requireAuth, async (req, res, next) => {
  try {
    const post = await findPost(req.params.id);
    if (!post || post.status === 'removed' || (post.userId !== req.user.id && !isAdmin(req.user))) {
      return res.status(404).json({ error: 'Post not found' });
    }
    await pool.query("UPDATE forum_posts SET status = 'removed' WHERE id = ?", [post.id]);
    if (post.userId !== req.user.id) {
      await audit.record(req, { category: 'content', action: 'forum_post_removed', target: post.title || `#${post.id}`, deletion: true });
    }
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});

// POST /api/forum/posts/:id/like - likes, or takes the like back.
router.post('/posts/:id/like', requireAuth, async (req, res, next) => {
  try {
    const post = await findPost(req.params.id);
    if (!post || post.status !== 'published') return res.status(404).json({ error: 'Post not found' });
    const [removed] = await pool.query('DELETE FROM forum_likes WHERE post_id = ? AND user_id = ?', [post.id, req.user.id]);
    const liked = !removed.affectedRows;
    if (liked) await pool.query('INSERT INTO forum_likes (post_id, user_id) VALUES (?, ?)', [post.id, req.user.id]);
    const [[{ n }]] = await pool.query('SELECT COUNT(*) AS n FROM forum_likes WHERE post_id = ?', [post.id]);
    res.json({ liked, likeCount: Number(n) });
  } catch (err) {
    next(err);
  }
});

// GET /api/forum/posts/:id/comments
router.get('/posts/:id/comments', async (req, res, next) => {
  try {
    const post = await findPost(req.params.id);
    if (!post || post.status !== 'published') return res.status(404).json({ error: 'Post not found' });
    const [rows] = await pool.query(
      `SELECT c.id, c.body, c.created_at AS createdAt, c.user_id AS userId,
              u.name AS authorName, (u.deleted_at IS NOT NULL) AS authorDeleted, u.role AS authorRole
         FROM forum_comments c JOIN users u ON u.id = c.user_id
        WHERE c.post_id = ? AND c.status = 'visible' ORDER BY c.id LIMIT 200`,
      [post.id],
    );
    res.json(
      rows.map((r) => ({
        id: r.id,
        body: r.body,
        createdAt: r.createdAt,
        userId: r.userId,
        author: {
          name: r.authorDeleted ? null : r.authorName,
          verified: ['pharmacy_admin', 'platform_admin'].includes(r.authorRole),
        },
      })),
    );
  } catch (err) {
    next(err);
  }
});

// POST /api/forum/posts/:id/comments { body }
router.post('/posts/:id/comments', requireAuth, async (req, res, next) => {
  try {
    const post = await findPost(req.params.id);
    if (!post || post.status !== 'published') return res.status(404).json({ error: 'Post not found' });
    const body = typeof req.body?.body === 'string' ? req.body.body.trim() : '';
    if (!body || body.length > forum.COMMENT_MAX) {
      return res.status(400).json({ error: `body must be 1 to ${forum.COMMENT_MAX} characters` });
    }
    if ((await postsToday('forum_comments', req.user.id)) >= forum.COMMENTS_PER_DAY) {
      return res.status(429).json({ error: `You can comment ${forum.COMMENTS_PER_DAY} times a day` });
    }
    const [result] = await pool.query('INSERT INTO forum_comments (post_id, user_id, body) VALUES (?, ?, ?)', [post.id, req.user.id, body]);
    res.status(201).json({ id: result.insertId });
  } catch (err) {
    next(err);
  }
});

// DELETE /api/forum/comments/:id
router.delete('/comments/:id', requireAuth, async (req, res, next) => {
  try {
    const [rows] = await pool.query("SELECT id, user_id AS userId FROM forum_comments WHERE id = ? AND status = 'visible'", [Number(req.params.id) || 0]);
    const comment = rows[0];
    if (!comment || (comment.userId !== req.user.id && !isAdmin(req.user))) {
      return res.status(404).json({ error: 'Comment not found' });
    }
    await pool.query("UPDATE forum_comments SET status = 'removed' WHERE id = ?", [comment.id]);
    if (comment.userId !== req.user.id) {
      await audit.record(req, { category: 'content', action: 'forum_comment_removed', target: `#${comment.id}`, deletion: true });
    }
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});

// POST /api/forum/posts/:id/report and /comments/:id/report { reason }
async function report(req, res, next, type) {
  try {
    const id = Number(req.params.id) || 0;
    const reason = typeof req.body?.reason === 'string' ? req.body.reason.trim() : '';
    if (reason.length < 3 || reason.length > 255) {
      return res.status(400).json({ error: 'reason must be 3 to 255 characters' });
    }
    const [exists] = await pool.query(
      type === 'post'
        ? "SELECT id FROM forum_posts WHERE id = ? AND status = 'published'"
        : "SELECT id FROM forum_comments WHERE id = ? AND status = 'visible'",
      [id],
    );
    if (!exists.length) return res.status(404).json({ error: `${type} not found` });
    await pool.query(
      `INSERT INTO forum_reports (target_type, target_id, user_id, reason) VALUES (?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE reason = VALUES(reason), resolved = FALSE`,
      [type, id, req.user.id, reason],
    );
    res.status(201).json({ reported: true });
  } catch (err) {
    next(err);
  }
}
router.post('/posts/:id/report', requireAuth, (req, res, next) => report(req, res, next, 'post'));
router.post('/comments/:id/report', requireAuth, (req, res, next) => report(req, res, next, 'comment'));

// ---- moderation (system administrators) ----------------------------------------------

// GET /api/forum/admin/pending - posts waiting for a decision, oldest first.
router.get('/admin/pending', requireAuth, requireRole('platform_admin'), async (req, res, next) => {
  try {
    const [rows] = await pool.query(
      `SELECT ${POST_SELECT} FROM forum_posts p JOIN users u ON u.id = p.user_id
        WHERE p.status = 'pending' ORDER BY p.id LIMIT 100`,
      [req.user.id],
    );
    res.json(rows.map((r) => postRow(r, req.user.id)));
  } catch (err) {
    next(err);
  }
});

async function decide(req, res, next, status) {
  try {
    const post = await findPost(req.params.id);
    if (!post || post.status !== 'pending') return res.status(404).json({ error: 'No pending post with this id' });
    const note = typeof req.body?.note === 'string' ? req.body.note.trim().slice(0, 255) : '';
    if (status === 'rejected' && !note) return res.status(400).json({ error: 'A reason is needed to reject a post' });
    await pool.query(
      'UPDATE forum_posts SET status = ?, review_note = ?, reviewed_by = ?, reviewed_at = NOW() WHERE id = ?',
      [status, note || null, req.user.id, post.id],
    );
    await audit.record(req, {
      category: 'content',
      action: status === 'published' ? 'forum_post_approved' : 'forum_post_rejected',
      target: post.title || `#${post.id}`,
    });
    res.json({ id: post.id, status });
  } catch (err) {
    next(err);
  }
}
// POST /api/forum/admin/posts/:id/suggest {language?} - a suggested decision for a pending
// post: rule checks, and the AI model's reading when it is set up. It decides nothing.
router.post('/admin/posts/:id/suggest', requireAuth, requireRole('platform_admin'), rateLimit({ windowMs: 60 * 1000, max: 20 }), async (req, res, next) => {
  try {
    const post = await findPost(req.params.id);
    if (!post || post.status !== 'pending') return res.status(404).json({ error: 'No pending post with this id' });
    const [[full]] = await pool.query('SELECT title, body, category, video_url AS videoUrl FROM forum_posts WHERE id = ?', [post.id]);
    const language = req.body?.language === 'en' ? 'en' : 'ar';
    if (moderation.provider() !== 'demo' && !assistant.takeQuota(req.user.id)) {
      return res.json({ ...moderation.fromRules(full), note: 'daily_limit' });
    }
    res.json(await moderation.suggest(full, language));
  } catch (err) {
    next(err);
  }
});
router.post('/admin/posts/:id/approve', requireAuth, requireRole('platform_admin'), (req, res, next) => decide(req, res, next, 'published'));
router.post('/admin/posts/:id/reject', requireAuth, requireRole('platform_admin'), (req, res, next) => decide(req, res, next, 'rejected'));

// GET /api/forum/admin/reports - open reports with the reported text.
router.get('/admin/reports', requireAuth, requireRole('platform_admin'), async (req, res, next) => {
  try {
    const [rows] = await pool.query(
      `SELECT r.id, r.target_type AS targetType, r.target_id AS targetId, r.reason,
              r.created_at AS createdAt, reporter.name AS reporterName,
              COALESCE(p.title, SUBSTRING(c.body, 1, 80)) AS excerpt,
              COALESCE(p.status, c.status) AS targetStatus,
              COALESCE(c.post_id, p.id) AS postId
         FROM forum_reports r
         JOIN users reporter ON reporter.id = r.user_id
         LEFT JOIN forum_posts p ON r.target_type = 'post' AND p.id = r.target_id
         LEFT JOIN forum_comments c ON r.target_type = 'comment' AND c.id = r.target_id
        WHERE r.resolved = FALSE ORDER BY r.id LIMIT 100`,
    );
    res.json(rows);
  } catch (err) {
    next(err);
  }
});

// POST /api/forum/admin/reports/:id/resolve
router.post('/admin/reports/:id/resolve', requireAuth, requireRole('platform_admin'), async (req, res, next) => {
  try {
    const [result] = await pool.query('UPDATE forum_reports SET resolved = TRUE WHERE id = ?', [Number(req.params.id) || 0]);
    if (!result.affectedRows) return res.status(404).json({ error: 'Report not found' });
    res.json({ resolved: true });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
