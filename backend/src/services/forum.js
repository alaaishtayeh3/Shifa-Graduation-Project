// Rules for forum content: what a post may contain and how a video link is read.
const CATEGORIES = ['tips', 'medicines', 'nutrition', 'children', 'chronic', 'general'];

const TITLE_MIN = 5;
const TITLE_MAX = 150;
const BODY_MIN = 20;
const BODY_MAX = 5000;
const COMMENT_MAX = 1000;

// Posts and comments a user may write per day, so one account cannot flood the forum.
const POSTS_PER_DAY = 5;
const COMMENTS_PER_DAY = 30;

const YOUTUBE_HOSTS = new Set(['youtube.com', 'www.youtube.com', 'm.youtube.com', 'youtu.be']);
const VIDEO_ID = /^[A-Za-z0-9_-]{11}$/;

// Returns the clean watch address for a YouTube link, or null if it is not one.
function normalizeVideoUrl(value) {
  if (typeof value !== 'string') return null;
  let url;
  try {
    url = new URL(value.trim());
  } catch (_) {
    return null;
  }
  if (url.protocol !== 'https:' || !YOUTUBE_HOSTS.has(url.hostname)) return null;
  let id = null;
  if (url.hostname === 'youtu.be') id = url.pathname.slice(1);
  else if (url.pathname === '/watch') id = url.searchParams.get('v');
  else if (url.pathname.startsWith('/shorts/') || url.pathname.startsWith('/embed/')) {
    id = url.pathname.split('/')[2];
  }
  return id && VIDEO_ID.test(id) ? `https://www.youtube.com/watch?v=${id}` : null;
}

// Checks the fields of a new post. Returns { error } or { values }.
function validatePost(body) {
  const { title, body: text, category = 'general', videoUrl = null } = body || {};
  if (typeof title !== 'string' || title.trim().length < TITLE_MIN || title.trim().length > TITLE_MAX) {
    return { error: `title must be ${TITLE_MIN} to ${TITLE_MAX} characters` };
  }
  if (typeof text !== 'string' || text.trim().length < BODY_MIN || text.trim().length > BODY_MAX) {
    return { error: `body must be ${BODY_MIN} to ${BODY_MAX} characters` };
  }
  if (!CATEGORIES.includes(category)) {
    return { error: `category must be one of ${CATEGORIES.join(', ')}` };
  }
  let video = null;
  if (videoUrl !== null && videoUrl !== '') {
    video = normalizeVideoUrl(videoUrl);
    if (!video) return { error: 'videoUrl must be a YouTube link (https)' };
  }
  return { values: { title: title.trim(), body: text.trim(), category, videoUrl: video } };
}

module.exports = {
  CATEGORIES,
  COMMENT_MAX,
  POSTS_PER_DAY,
  COMMENTS_PER_DAY,
  normalizeVideoUrl,
  validatePost,
};
