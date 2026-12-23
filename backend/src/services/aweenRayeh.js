// Checkpoint updates from the "رايح وين؟" (Aween Rayeh) partner API.
//
// The key stays on this server (their guide forbids putting it in an app). Answers are kept
// for 30 seconds and shared by every user, because the key allows only 30 requests a minute
// and their edge cache refreshes every 15 seconds anyway. When they cannot be reached, the
// last good answer is served for up to 30 minutes, marked as stale.
//
// Their guide says the checkpoint list has no coordinates and no status values, only when the
// status of each direction last changed. If status fields do appear (entering_status /
// leaving_status), they are read and passed on; otherwise the status is null.

const DEFAULT_BASE_URL = 'https://db.aweenrayeh.com';
const FRESH_MS = 30 * 1000;
const STALE_MS = 30 * 60 * 1000;

const SOURCE = {
  name: { ar: 'تطبيق رايح وين؟', en: 'Aween Rayeh (رايح وين؟)' },
  url: 'https://aweenrayeh.com',
};

class RoadDataError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

let httpFetch = (...args) => fetch(...args);
function setFetch(fake) {
  httpFetch = fake || ((...args) => fetch(...args));
}

let cache = null; // { at, data }
let blockedUntil = 0; // after a 429, wait before asking again
let inflight = null;

function resetCache() {
  cache = null;
  blockedUntil = 0;
  inflight = null;
}

const configured = () => !!process.env.AWEENRAYEH_API_KEY;

// Normalises a status word to open / congested / closed, keeping the original text.
function readStatus(value) {
  if (typeof value !== 'string' || !value.trim()) return null;
  const text = value.trim();
  const t = text.replace(/[أإآ]/g, 'ا').replace(/ة/g, 'ه').toLowerCase();
  let state = 'unknown';
  if (/مغلق|سكر|مسكر|closed/.test(t)) state = 'closed';
  else if (/ازمه|زحم|مزدحم|بطي|congest|slow|busy/.test(t)) state = 'congested';
  else if (/سالك|مفتوح|فاتح|open|clear/.test(t)) state = 'open';
  return { state, text };
}

const str = (v) => (typeof v === 'string' && v.trim() ? v.trim() : null);

function normaliseCheckpoint(row) {
  if (!row || typeof row !== 'object') return null;
  const id = str(row.id);
  const name = str(row.checkpoint);
  if (!id || !name) return null;
  return {
    id,
    name,
    city: str(row.city),
    entering: {
      status: readStatus(row.entering_status),
      updatedAt: str(row.entering_status_last_updated),
    },
    leaving: {
      status: readStatus(row.leaving_status),
      updatedAt: str(row.leaving_status_last_updated),
    },
  };
}

async function download() {
  const base = (process.env.AWEENRAYEH_BASE_URL || DEFAULT_BASE_URL).replace(/\/+$/, '');
  let response;
  try {
    response = await httpFetch(`${base}/v1/partner/checkpoints`, {
      headers: { 'X-Api-Key': process.env.AWEENRAYEH_API_KEY, Accept: 'application/json' },
      signal: AbortSignal.timeout(15000),
    });
  } catch (err) {
    console.error('Checkpoints: could not reach Aween Rayeh:', err.message);
    throw new RoadDataError(503, 'Checkpoint updates are not available right now');
  }
  if (response.status === 429) {
    const wait = Number(response.headers && response.headers.get && response.headers.get('retry-after')) || 60;
    blockedUntil = Date.now() + wait * 1000;
    throw new RoadDataError(503, 'Checkpoint updates are busy, please try again in a minute');
  }
  if (response.status === 401 || response.status === 403) {
    console.error(`Checkpoints: Aween Rayeh refused the key (${response.status})`);
    throw new RoadDataError(503, 'Checkpoint updates are not set up correctly');
  }
  if (!response.ok) {
    console.error(`Checkpoints: Aween Rayeh answered ${response.status}`);
    throw new RoadDataError(503, 'Checkpoint updates are not available right now');
  }
  let body;
  try {
    body = await response.json();
  } catch (_) {
    throw new RoadDataError(503, 'Checkpoint updates are not available right now');
  }
  const rows = Array.isArray(body && body.checkpoints) ? body.checkpoints : [];
  const checkpoints = rows.map(normaliseCheckpoint).filter(Boolean);
  checkpoints.sort((a, b) => (a.city || '').localeCompare(b.city || '', 'ar') || a.name.localeCompare(b.name, 'ar'));
  return { generatedAt: str(body && body.generatedAt), checkpoints };
}

// The board the route sends: { configured, source, generatedAt, fetchedAt, stale, checkpoints }.
async function checkpoints() {
  if (!configured()) {
    return { configured: false, source: SOURCE, generatedAt: null, fetchedAt: null, stale: false, checkpoints: [] };
  }
  const now = Date.now();
  const answer = (entry, stale) => ({
    configured: true,
    source: SOURCE,
    generatedAt: entry.data.generatedAt,
    fetchedAt: new Date(entry.at).toISOString(),
    stale,
    checkpoints: entry.data.checkpoints,
  });

  if (cache && now - cache.at < FRESH_MS) return answer(cache, false);
  if (now < blockedUntil) {
    if (cache && now - cache.at < STALE_MS) return answer(cache, true);
    throw new RoadDataError(503, 'Checkpoint updates are busy, please try again in a minute');
  }

  // One download at a time, however many people open the page together.
  if (!inflight) {
    inflight = download()
      .then((data) => {
        cache = { at: Date.now(), data };
        return cache;
      })
      .finally(() => {
        inflight = null;
      });
  }
  try {
    return answer(await inflight, false);
  } catch (err) {
    if (cache && Date.now() - cache.at < STALE_MS) return answer(cache, true);
    throw err;
  }
}

module.exports = { checkpoints, readStatus, normaliseCheckpoint, setFetch, resetCache, RoadDataError, SOURCE };
