// Health forum: posting, approval, comments, likes, reports and moderation.
// Run with the other suites on a throwaway database (see tests/run-all.js).
const path = require('path');
const ROOT = path.resolve(__dirname, '..');
require('dotenv').config({ path: path.join(ROOT, '.env') });
const pool = require('../src/config/db');

const BASE = process.env.TEST_API_URL || 'http://localhost:3000/api';
const tag = Math.floor(Math.random() * 1e9);
let failures = 0;
let total = 0;
const users = [];

function check(name, ok, extra = '') {
  total++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${ok ? '' : `  -> ${extra}`}`);
  if (!ok) failures++;
}

async function call(method, route, { body, token } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  const response = await fetch(`${BASE}${route}`, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  let data = null;
  try {
    data = await response.json();
  } catch (_) {
    // A 204 response has no body.
  }
  return { status: response.status, data };
}

async function register(label, role) {
  const email = `${label}${tag}@test.local`;
  const response = await call('POST', '/auth/register', {
    body: { name: label, email, password: 'password123' },
  });
  if (response.status !== 201) throw new Error(`Could not create account: ${JSON.stringify(response)}`);
  users.push(email);
  if (!role) return { ...response.data.user, token: response.data.token };
  await pool.query('UPDATE users SET role = ? WHERE id = ?', [role, response.data.user.id]);
  const login = await call('POST', '/auth/login', { body: { email, password: 'password123' } });
  return { ...login.data.user, token: login.data.token };
}

const goodPost = {
  title: 'Drinking enough water',
  body: 'Drinking enough water during the day helps with headaches and tiredness.',
  category: 'tips',
};

(async () => {
  const writer = await register('writer');
  const reader = await register('reader');
  const admin = await register('forumadmin', 'platform_admin');
  const pharmacist = await register('forumpharm', 'pharmacy_admin');

  let response = await call('GET', '/forum/categories');
  check('the categories are public', response.status === 200 && response.data.includes('tips'), JSON.stringify(response));

  response = await call('POST', '/forum/posts', { body: goodPost });
  check('posting needs a signed-in user', response.status === 401, JSON.stringify(response));

  // Validation.
  for (const [label, body] of [
    ['a short title', { ...goodPost, title: 'Hi' }],
    ['a short text', { ...goodPost, body: 'too short' }],
    ['an unknown category', { ...goodPost, category: 'politics' }],
    ['a video link that is not YouTube', { ...goodPost, videoUrl: 'https://evil.example/watch?v=dQw4w9WgXcQ' }],
    ['a video link without https', { ...goodPost, videoUrl: 'http://www.youtube.com/watch?v=dQw4w9WgXcQ' }],
  ]) {
    response = await call('POST', '/forum/posts', { token: writer.token, body });
    check(`${label} is rejected`, response.status === 400, JSON.stringify(response));
  }

  // A patient's post waits for approval.
  response = await call('POST', '/forum/posts', {
    token: writer.token,
    body: { ...goodPost, videoUrl: 'https://youtu.be/dQw4w9WgXcQ' },
  });
  const postId = response.data?.id;
  check('a patient post is held as pending', response.status === 201 && response.data.status === 'pending', JSON.stringify(response));

  let feed = await call('GET', '/forum/posts');
  check('a pending post is not in the public feed', feed.status === 200 && !feed.data.posts.some((p) => p.id === postId), JSON.stringify(feed.data));
  response = await call('GET', `/forum/posts/${postId}`, { token: reader.token });
  check('a pending post is hidden from other users', response.status === 404, JSON.stringify(response));
  response = await call('GET', `/forum/posts/${postId}`);
  check('a pending post is hidden from visitors', response.status === 404, JSON.stringify(response));
  response = await call('GET', `/forum/posts/${postId}`, { token: writer.token });
  check('the author can open their pending post', response.status === 200 && response.data.status === 'pending', JSON.stringify(response));
  response = await call('GET', '/forum/my-posts', { token: writer.token });
  check('my posts lists it', response.status === 200 && response.data.some((p) => p.id === postId), JSON.stringify(response));
  response = await call('POST', `/forum/posts/${postId}/like`, { token: reader.token });
  check('a pending post cannot be liked', response.status === 404, JSON.stringify(response));
  response = await call('POST', `/forum/posts/${postId}/comments`, { token: reader.token, body: { body: 'Hello' } });
  check('a pending post cannot be commented on', response.status === 404, JSON.stringify(response));

  // Moderation is for administrators only.
  for (const [token, label] of [[writer.token, 'a patient'], [pharmacist.token, 'a pharmacy manager']]) {
    response = await call('GET', '/forum/admin/pending', { token });
    check(`${label} cannot see the approval queue`, response.status === 403, JSON.stringify(response));
    response = await call('POST', `/forum/admin/posts/${postId}/approve`, { token });
    check(`${label} cannot approve posts`, response.status === 403, JSON.stringify(response));
  }

  response = await call('GET', '/forum/admin/pending', { token: admin.token });
  check('the queue shows the pending post', response.status === 200 && response.data.some((p) => p.id === postId), JSON.stringify(response));

  response = await call('POST', `/forum/admin/posts/${postId}/reject`, { token: admin.token, body: {} });
  check('rejecting needs a reason', response.status === 400, JSON.stringify(response));

  response = await call('POST', `/forum/admin/posts/${postId}/approve`, { token: admin.token });
  check('an administrator approves it', response.status === 200 && response.data.status === 'published', JSON.stringify(response));
  response = await call('POST', `/forum/admin/posts/${postId}/approve`, { token: admin.token });
  check('it cannot be approved twice', response.status === 404, JSON.stringify(response));

  feed = await call('GET', '/forum/posts');
  const inFeed = feed.data?.posts?.find((p) => p.id === postId);
  check('the approved post is public', !!inFeed, JSON.stringify(feed.data));
  check(
    'the video link is stored in its canonical form',
    inFeed?.videoUrl === 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
    inFeed?.videoUrl,
  );
  check('the author is named, with no badge for a patient', inFeed?.author.name === 'writer' && inFeed?.author.verified === false, JSON.stringify(inFeed?.author));
  check('the feed does not expose email or id of the author', !('email' in inFeed.author) && !('userId' in inFeed), JSON.stringify(inFeed));
  check('a visitor does not own the post', inFeed.mine === false, JSON.stringify(inFeed));
  feed = await call('GET', '/forum/posts', { token: writer.token });
  check('the author sees it as theirs', feed.data.posts.find((p) => p.id === postId)?.mine === true, JSON.stringify(feed.data));
  feed = await call('GET', '/forum/posts', { token: reader.token });
  check('another reader does not', feed.data.posts.find((p) => p.id === postId)?.mine === false, JSON.stringify(feed.data));

  response = await call('GET', '/forum/posts?category=children');
  check('the category filter works', response.status === 200 && !response.data.posts.some((p) => p.id === postId), JSON.stringify(response.data));
  response = await call('GET', '/forum/posts?category=politics');
  check('an unknown filter is rejected', response.status === 400, JSON.stringify(response));

  // Pharmacy managers publish straight away and carry a badge.
  response = await call('POST', '/forum/posts', { token: pharmacist.token, body: { ...goodPost, title: 'A tip from the pharmacy' } });
  const staffPostId = response.data?.id;
  check('a pharmacy manager post is published at once', response.status === 201 && response.data.status === 'published', JSON.stringify(response));
  feed = await call('GET', '/forum/posts');
  const staffPost = feed.data?.posts?.find((p) => p.id === staffPostId);
  check('and carries the verified badge', staffPost?.author.verified === true, JSON.stringify(staffPost?.author));
  check('newest posts come first', feed.data.posts[0].id === staffPostId, JSON.stringify(feed.data.posts.map((p) => p.id)));

  // Likes.
  response = await call('POST', `/forum/posts/${postId}/like`);
  check('liking needs a signed-in user', response.status === 401, JSON.stringify(response));
  response = await call('POST', `/forum/posts/${postId}/like`, { token: reader.token });
  check('a like is counted', response.status === 200 && response.data.liked === true && response.data.likeCount === 1, JSON.stringify(response));
  response = await call('GET', `/forum/posts/${postId}`, { token: reader.token });
  check('the reader sees their own like', response.data.likedByMe === true && response.data.likeCount === 1, JSON.stringify(response.data));
  response = await call('GET', `/forum/posts/${postId}`);
  check('a visitor sees the count but no like of their own', response.data.likedByMe === false && response.data.likeCount === 1, JSON.stringify(response.data));
  response = await call('POST', `/forum/posts/${postId}/like`, { token: reader.token });
  check('liking again takes the like back', response.data.liked === false && response.data.likeCount === 0, JSON.stringify(response));

  // Comments.
  response = await call('GET', `/forum/posts/${postId}/comments`);
  check('a post starts with no comments', response.status === 200 && response.data.length === 0, JSON.stringify(response));
  for (const text of ['', '   ', 'x'.repeat(1001)]) {
    response = await call('POST', `/forum/posts/${postId}/comments`, { token: reader.token, body: { body: text } });
    check(`a comment of ${text.trim().length} characters is rejected`, response.status === 400, JSON.stringify(response));
  }
  response = await call('POST', `/forum/posts/${postId}/comments`, { token: reader.token, body: { body: 'Thank you, useful.' } });
  const commentId = response.data?.id;
  check('a comment is added', response.status === 201 && !!commentId, JSON.stringify(response));
  response = await call('GET', `/forum/posts/${postId}/comments`);
  check('comments are public and name their author', response.data.length === 1 && response.data[0].author.name === 'reader', JSON.stringify(response.data));
  response = await call('GET', `/forum/posts/${postId}`);
  check('the comment count follows', response.data.commentCount === 1, JSON.stringify(response.data));

  response = await call('DELETE', `/forum/comments/${commentId}`, { token: writer.token });
  check("someone else's comment cannot be deleted", response.status === 404, JSON.stringify(response));

  // Reports.
  response = await call('POST', `/forum/posts/${postId}/report`, { token: reader.token, body: { reason: '' } });
  check('a report needs a reason', response.status === 400, JSON.stringify(response));
  response = await call('POST', `/forum/posts/${postId}/report`, { token: reader.token, body: { reason: 'Misleading advice' } });
  check('a post can be reported', response.status === 201, JSON.stringify(response));
  response = await call('POST', `/forum/posts/${postId}/report`, { token: reader.token, body: { reason: 'Misleading advice, again' } });
  check('reporting twice does not add a second report', response.status === 201, JSON.stringify(response));
  response = await call('POST', `/forum/comments/${commentId}/report`, { token: writer.token, body: { reason: 'Rude' } });
  check('a comment can be reported', response.status === 201, JSON.stringify(response));
  response = await call('POST', '/forum/posts/999999999/report', { token: reader.token, body: { reason: 'Nothing here' } });
  check('reporting a missing post fails', response.status === 404, JSON.stringify(response));

  response = await call('GET', '/forum/admin/reports', { token: reader.token });
  check('a patient cannot read reports', response.status === 403, JSON.stringify(response));
  response = await call('GET', '/forum/admin/reports', { token: admin.token });
  const mine = (response.data || []).filter((r) => r.targetId === postId || r.targetId === commentId);
  check('the administrator sees one report per target', response.status === 200 && mine.length === 2, JSON.stringify(response.data));
  const postReport = mine.find((r) => r.targetType === 'post');
  check('a report carries the reported text', postReport?.excerpt === goodPost.title, JSON.stringify(postReport));
  response = await call('POST', `/forum/admin/reports/${postReport.id}/resolve`, { token: admin.token });
  check('a report can be resolved', response.status === 200, JSON.stringify(response));
  response = await call('GET', '/forum/admin/reports', { token: admin.token });
  check('and leaves the list', !response.data.some((r) => r.id === postReport.id), JSON.stringify(response.data));

  // Removal.
  response = await call('DELETE', `/forum/comments/${commentId}`, { token: admin.token });
  check('an administrator removes a comment', response.status === 204, JSON.stringify(response));
  response = await call('GET', `/forum/posts/${postId}/comments`);
  check('it is gone from the post', response.data.length === 0, JSON.stringify(response.data));

  response = await call('DELETE', `/forum/posts/${postId}`, { token: reader.token });
  check("a stranger cannot delete someone's post", response.status === 404, JSON.stringify(response));
  response = await call('DELETE', `/forum/posts/${postId}`, { token: writer.token });
  check('the author deletes their post', response.status === 204, JSON.stringify(response));
  response = await call('GET', `/forum/posts/${postId}`);
  check('a deleted post is gone for everyone', response.status === 404, JSON.stringify(response));
  response = await call('GET', `/forum/posts/${postId}`, { token: writer.token });
  check('even for its author', response.status === 404, JSON.stringify(response));

  // A rejected post stays with its author, with the reason.
  response = await call('POST', '/forum/posts', { token: writer.token, body: { ...goodPost, title: 'Miracle cure for everything' } });
  const badId = response.data.id;
  response = await call('POST', `/forum/admin/posts/${badId}/reject`, { token: admin.token, body: { note: 'Unproven health claim' } });
  check('an administrator rejects with a reason', response.status === 200 && response.data.status === 'rejected', JSON.stringify(response));
  response = await call('GET', '/forum/my-posts', { token: writer.token });
  const rejected = response.data.find((p) => p.id === badId);
  check('the author sees the reason', rejected?.status === 'rejected' && rejected.reviewNote === 'Unproven health claim', JSON.stringify(rejected));
  response = await call('GET', `/forum/posts/${badId}`, { token: reader.token });
  check('a rejected post stays hidden from others', response.status === 404, JSON.stringify(response));

  // The audit log records administrator decisions.
  const [audit] = await pool.query("SELECT COUNT(*) AS n FROM audit_log WHERE category = 'content' AND actor_id = ?", [admin.id]);
  check('moderation is written to the activity log', audit[0].n === 3, JSON.stringify(audit));

  // A daily limit keeps one account from flooding the forum.
  const spammer = await register('spammer');
  let last;
  for (let i = 0; i < 6; i++) {
    last = await call('POST', '/forum/posts', { token: spammer.token, body: { ...goodPost, title: `Daily limit post ${i}` } });
  }
  check('there is a daily limit on posts', last.status === 429, JSON.stringify(last));

  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exitCode = failures ? 1 : 0;
})()
  .catch((err) => {
    console.error(err);
    process.exitCode = 1;
  })
  .finally(async () => {
    if (users.length) await pool.query('DELETE FROM users WHERE email IN (?)', [users]);
    await pool.end();
  });
