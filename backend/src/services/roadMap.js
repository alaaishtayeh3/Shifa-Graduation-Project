// Checkpoints for the map, across the whole West Bank.
//
// Positions come from Palestine Data (https://live-api.zaidlab.xyz/docs/partner), which needs
// no key and returns at most 50 checkpoints per question, nearest first. So the West Bank is
// asked about a few points at a time, and an area that holds more than 50 is asked again in
// four smaller pieces. One copy is shared by everyone for two minutes (their limit is 120
// reads a minute per address); when they cannot be reached the last copy is served for up to
// 30 minutes, marked as stale.
//
// Aween Rayeh ("رايح وين؟") has fresher status but no positions. When one of its checkpoints
// has the same name as a Palestine Data one, its status is put on that point.

const aweenRayeh = require('./aweenRayeh');

const BASE_URL = 'https://live-api.zaidlab.xyz';
const FRESH_MS = 2 * 60 * 1000;
const SERVE_WHILE_REFRESHING_MS = 10 * 60 * 1000;
const STALE_MS = 30 * 60 * 1000;
const PAGE = 50;

const SOURCE = {
  name: { ar: 'بيانات فلسطين (Palestine Data)', en: 'Palestine Data' },
  url: 'https://live-api.zaidlab.xyz',
};

// Points that together cover the West Bank, north to south, with the radius to ask about.
const AREAS = [
  [32.46, 35.3, 15], // Jenin
  [32.32, 35.37, 15], // Tubas
  [32.31, 35.03, 15], // Tulkarm
  [32.22, 35.25, 15], // Nablus
  [32.19, 34.97, 15], // Qalqilya
  [32.08, 35.18, 15], // Salfit
  [31.9, 35.2, 15], // Ramallah
  [31.86, 35.46, 15], // Jericho
  [31.78, 35.23, 15], // Jerusalem
  [31.7, 35.2, 15], // Bethlehem
  [31.53, 35.1, 15], // Hebron
  [31.4, 35.08, 15], // south of Hebron
];

let httpFetch = (...args) => fetch(...args);
function setFetch(fake) {
  httpFetch = fake || ((...args) => fetch(...args));
}

let cache = null; // { at, points }
let blockedUntil = 0;
let inflight = null;

function resetCache() {
  cache = null;
  blockedUntil = 0;
  inflight = null;
}

class MapDataError extends Error {
  constructor(message) {
    super(message);
    this.status = 503;
  }
}

const FLOW = { open: 'open', congested: 'congested', slow: 'congested', closed: 'closed' };

async function ask(lat, lon, radius) {
  const base = (process.env.PALESTINE_DATA_BASE_URL || BASE_URL).replace(/\/+$/, '');
  const url = `${base}/v2/checkpoints/nearby?lat=${lat}&lon=${lon}&radius_km=${radius}&limit=${PAGE}`;
  let response;
  try {
    response = await httpFetch(url, { headers: { Accept: 'application/json' }, signal: AbortSignal.timeout(15000) });
  } catch (err) {
    throw new MapDataError(`Palestine Data could not be reached: ${err.message}`);
  }
  if (response.status === 429) {
    const wait = Number(response.headers && response.headers.get && response.headers.get('retry-after')) || 60;
    blockedUntil = Date.now() + wait * 1000;
    throw new MapDataError('Palestine Data asked us to slow down');
  }
  if (!response.ok) throw new MapDataError(`Palestine Data answered ${response.status}`);
  const body = await response.json();
  return {
    inRadius: Number(body && body.counts && body.counts.in_radius) || 0,
    rows: Array.isArray(body && body.results) ? body.results : [],
  };
}

// Asks about one area; if it holds more than one page, asks about four smaller pieces of it.
async function collect(lat, lon, radius, found, depth = 0) {
  const { inRadius, rows } = await ask(lat, lon, radius);
  for (const row of rows) {
    if (row && row.place_id != null && typeof row.lat === 'number' && typeof row.lon === 'number') {
      found.set(row.place_id, row);
    }
  }
  if (inRadius > rows.length && depth < 2) {
    const half = radius / 2;
    const dLat = half / 111;
    const dLon = half / (111 * Math.cos((lat * Math.PI) / 180));
    for (const [sy, sx] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) {
      await collect(+(lat + sy * dLat).toFixed(4), +(lon + sx * dLon).toFixed(4), +(half * 1.2).toFixed(1), found, depth + 1);
    }
  }
}

async function download() {
  const found = new Map();
  for (const [lat, lon, radius] of AREAS) await collect(lat, lon, radius, found);
  return [...found.values()].map((row) => ({
    id: `pd-${row.place_id}`,
    name: String(row.name || '').trim(),
    nameEn: String(row.name_en || row.name || '').trim(),
    lat: row.lat,
    lon: row.lon,
    state: FLOW[row.flow] || 'unknown',
    ageMinutes: typeof row.age_minutes === 'number' && FLOW[row.flow] ? Math.round(row.age_minutes) : null,
  })).filter((p) => p.name);
}

function refresh() {
  if (!inflight) {
    inflight = download()
      .then((points) => {
        cache = { at: Date.now(), points };
        return cache;
      })
      .finally(() => {
        inflight = null;
      });
  }
  return inflight;
}

async function palestineData() {
  const now = Date.now();
  if (cache && now - cache.at < FRESH_MS) return { points: cache.points, stale: false };
  if (now < blockedUntil) {
    if (cache && now - cache.at < STALE_MS) return { points: cache.points, stale: true };
    throw new MapDataError('Palestine Data asked us to slow down');
  }
  // Asking the whole West Bank takes several seconds, so a copy a few minutes old is served
  // at once while a new one is fetched in the background.
  if (cache && now - cache.at < SERVE_WHILE_REFRESHING_MS) {
    refresh().catch((err) => console.error('Road map:', err.message));
    return { points: cache.points, stale: false };
  }
  try {
    return { points: (await refresh()).points, stale: false };
  } catch (err) {
    console.error('Road map:', err.message);
    if (cache && Date.now() - cache.at < STALE_MS) return { points: cache.points, stale: true };
    throw err;
  }
}

// Arabic names written the same way: no diacritics, one alef, ة as ه, no "ال", no words
// such as حاجز / مدخل / دوار, nothing in brackets.
const FILLER = new Set(['حاجز', 'مدخل', 'اشارات', 'اشاره', 'دوار', 'بوابه', 'مفرق']);
function normaliseName(value) {
  return String(value || '')
    .normalize('NFKC')
    .replace(/[\u064B-\u065F\u0670\u0640]/g, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/ى/g, 'ي')
    .replace(/\(.*?\)/g, ' ')
    .replace(/[^\u0600-\u06FFa-z0-9]+/gi, ' ')
    .toLowerCase()
    .split(' ')
    .map((word) => (word.startsWith('ال') && word.length > 3 ? word.slice(2) : word))
    .filter((word) => word && !FILLER.has(word))
    .join(' ');
}

const SEVERITY = { unknown: 0, open: 1, congested: 2, closed: 3 };

// Puts Aween Rayeh's status on the points that share a name with one of its checkpoints.
function merge(points, rayeh) {
  const byName = new Map();
  for (const c of rayeh) {
    const key = normaliseName(c.name);
    if (!key) continue;
    // A name that appears twice cannot say which point it is.
    byName.set(key, byName.has(key) ? null : c);
  }
  return points.map((p) => {
    const match = byName.get(normaliseName(p.name));
    const entering = match && match.entering.status;
    const leaving = match && match.leaving.status;
    if (!entering && !leaving) return { ...p, source: 'palestinedata' };
    const worst = [entering, leaving]
      .filter(Boolean)
      .reduce((a, b) => (SEVERITY[b.state] > SEVERITY[a.state] ? b : a));
    const times = [match.entering.updatedAt, match.leaving.updatedAt].filter(Boolean).sort();
    return {
      ...p,
      state: worst.state,
      ageMinutes: null,
      entering: entering ? entering.text : null,
      leaving: leaving ? leaving.text : null,
      updatedAt: times.length ? times[times.length - 1] : null,
      source: 'aweenrayeh',
    };
  });
}

// What the map route sends: { checkpoints, sources: {palestineData, aweenRayeh}, stale }.
async function mapCheckpoints() {
  const { points, stale } = await palestineData();
  let rayeh = [];
  let rayehOk = false;
  try {
    const board = await aweenRayeh.checkpoints();
    rayeh = board.checkpoints;
    rayehOk = board.configured && rayeh.length > 0;
  } catch (_) {
    // Without Aween Rayeh the map still has Palestine Data's own readings.
  }
  return {
    checkpoints: merge(points, rayeh),
    sources: {
      palestineData: SOURCE,
      aweenRayeh: rayehOk ? aweenRayeh.SOURCE : null,
    },
    stale,
  };
}

module.exports = { mapCheckpoints, merge, normaliseName, setFetch, resetCache, MapDataError, AREAS };
