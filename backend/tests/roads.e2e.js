// Checkpoint updates from Aween Rayeh: parsing, the shared cache, the rate-limit pause and
// stale answers, all with a fake network; then the route on the test server, which runs with
// no key (see run-all.js) so it never calls the real service.
const path = require('path');
const ROOT = path.resolve(__dirname, '..');
require('dotenv').config({ path: path.join(ROOT, '.env') });

const BASE = process.env.TEST_API_URL || 'http://localhost:3000/api';
let failures = 0;
let total = 0;

function check(name, ok, extra = '') {
  total++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${ok ? '' : `  -> ${extra}`}`);
  if (!ok) failures++;
}

const row = (id, city, checkpoint, extra = {}) => ({
  id,
  city,
  checkpoint,
  entering_status_last_updated: '2026-08-16T18:28:32',
  leaving_status_last_updated: '2026-08-16T17:00:00',
  ...extra,
});

function reply(status, body, headers = {}) {
  return {
    ok: status >= 200 && status < 300,
    status,
    headers: { get: (name) => headers[name.toLowerCase()] ?? null },
    json: async () => body,
  };
}

async function offline() {
  const roads = require('../src/services/aweenRayeh');
  const keep = { key: process.env.AWEENRAYEH_API_KEY, base: process.env.AWEENRAYEH_BASE_URL };
  delete process.env.AWEENRAYEH_BASE_URL;
  const quiet = console.error;
  const realNow = Date.now;
  let clock = realNow();
  Date.now = () => clock;

  try {
    // Status words.
    for (const [word, state] of [['سالك', 'open'], ['مفتوح', 'open'], ['مغلق', 'closed'], ['مسكر', 'closed'], ['أزمة', 'congested'], ['ازمة خفيفة', 'congested'], ['open', 'open'], ['غير معروف', 'unknown']]) {
      check(`"${word}" reads as ${state}`, roads.readStatus(word).state === state && roads.readStatus(word).text === word, JSON.stringify(roads.readStatus(word)));
    }
    check('an empty status is null', roads.readStatus('') === null && roads.readStatus(undefined) === null);
    check('a row without a name is skipped', roads.normaliseCheckpoint({ id: 'x' }) === null && roads.normaliseCheckpoint(null) === null);

    // No key: nothing is fetched.
    delete process.env.AWEENRAYEH_API_KEY;
    roads.resetCache();
    let calls = 0;
    roads.setFetch(async () => { calls++; return reply(200, { checkpoints: [] }); });
    let out = await roads.checkpoints();
    check('without a key the board says it is not configured and nothing is fetched', out.configured === false && out.checkpoints.length === 0 && calls === 0, JSON.stringify(out));

    process.env.AWEENRAYEH_API_KEY = 'test-aween-key';
    let seen = null;
    roads.setFetch(async (url, options) => {
      calls++;
      seen = { url, options };
      return reply(200, {
        generatedAt: '2026-08-16T22:28:23.000Z',
        checkpoints: [
          row('b', 'نابلس', 'حوارة', { entering_status: 'سالك', leaving_status: 'أزمة' }),
          row('a', 'أريحا - طوباس', 'تياسير'),
          { id: 'bad' },
        ],
      });
    });
    calls = 0;
    out = await roads.checkpoints();
    check('the key goes in the X-Api-Key header to the partner endpoint', seen.url === 'https://db.aweenrayeh.com/v1/partner/checkpoints' && seen.options.headers['X-Api-Key'] === 'test-aween-key', JSON.stringify(seen));
    check('the board is configured, fresh and keeps generatedAt', out.configured === true && out.stale === false && out.generatedAt === '2026-08-16T22:28:23.000Z' && !!out.fetchedAt);
    check('bad rows are dropped and the rest sorted by city', out.checkpoints.length === 2 && out.checkpoints[0].city === 'أريحا - طوباس' && out.checkpoints[1].name === 'حوارة', JSON.stringify(out.checkpoints));
    const huwara = out.checkpoints[1];
    check('status fields are read when they are present', huwara.entering.status.state === 'open' && huwara.leaving.status.state === 'congested' && huwara.leaving.status.text === 'أزمة', JSON.stringify(huwara));
    const tayasir = out.checkpoints[0];
    check('without status fields only the update times are given', tayasir.entering.status === null && tayasir.entering.updatedAt === '2026-08-16T18:28:32' && tayasir.leaving.updatedAt === '2026-08-16T17:00:00', JSON.stringify(tayasir));
    check('the source is credited', out.source.name.ar === 'تطبيق رايح وين؟');
    check('nothing secret is in the answer', !JSON.stringify(out).includes('test-aween-key'));

    // Shared cache: many requests within 30 seconds make one call.
    calls = 0;
    await Promise.all([roads.checkpoints(), roads.checkpoints(), roads.checkpoints()]);
    check('answers are reused for 30 seconds', calls === 0, String(calls));
    clock += 31 * 1000;
    roads.setFetch(async () => { calls++; await new Promise((r) => setTimeout(r, 20)); return reply(200, { checkpoints: [row('c', 'رام الله', 'عطارة')] }); });
    const [first, second] = await Promise.all([roads.checkpoints(), roads.checkpoints()]);
    check('after 30 seconds one new download serves everyone at once', calls === 1 && first.checkpoints[0].name === 'عطارة' && second.checkpoints[0].name === 'عطارة', String(calls));

    // Failure: the last good answer is served as stale.
    clock += 31 * 1000;
    console.error = () => {};
    roads.setFetch(async () => reply(502, {}));
    out = await roads.checkpoints();
    console.error = quiet;
    check('when they fail, the last answer is served marked stale', out.stale === true && out.checkpoints[0].name === 'عطارة', JSON.stringify(out));

    // 429: wait as long as Retry-After says before asking again.
    roads.resetCache();
    calls = 0;
    roads.setFetch(async () => { calls++; return reply(429, {}, { 'retry-after': '60' }); });
    let error = null;
    try { await roads.checkpoints(); } catch (err) { error = err; }
    check('a 429 with nothing cached is a safe 503', error instanceof roads.RoadDataError && error.status === 503 && calls === 1);
    clock += 30 * 1000;
    error = null;
    try { await roads.checkpoints(); } catch (err) { error = err; }
    check('no new request is sent before Retry-After has passed', calls === 1 && error && error.status === 503, String(calls));
    clock += 31 * 1000;
    roads.setFetch(async () => { calls++; return reply(200, { checkpoints: [] }); });
    out = await roads.checkpoints();
    check('after Retry-After it asks again', calls === 2 && out.stale === false, String(calls));

    // A refused key and an unreachable service.
    for (const [label, fake] of [
      ['a refused key (401)', async () => reply(401, {})],
      ['no access to the endpoint (403)', async () => reply(403, {})],
      ['no network', async () => { throw new Error('ENOTFOUND'); }],
      ['a reply that is not JSON', async () => ({ ok: true, status: 200, headers: { get: () => null }, json: async () => { throw new Error('bad json'); } })],
    ]) {
      roads.resetCache();
      roads.setFetch(fake);
      error = null;
      console.error = () => {};
      try { await roads.checkpoints(); } catch (err) { error = err; }
      console.error = quiet;
      check(`${label} gives a safe 503`, error instanceof roads.RoadDataError && error.status === 503 && !/ENOTFOUND|json|key/i.test(error.message.replace('set up', '')), String(error && error.message));
    }

    roads.resetCache();
    process.env.AWEENRAYEH_BASE_URL = 'https://example.test/';
    roads.setFetch(async (url) => { seen = { url }; return reply(200, { checkpoints: [] }); });
    await roads.checkpoints();
    check('AWEENRAYEH_BASE_URL changes the address', seen.url === 'https://example.test/v1/partner/checkpoints', seen.url);
  } finally {
    console.error = quiet;
    Date.now = realNow;
    roads.setFetch(null);
    roads.resetCache();
    if (keep.key === undefined) delete process.env.AWEENRAYEH_API_KEY; else process.env.AWEENRAYEH_API_KEY = keep.key;
    if (keep.base === undefined) delete process.env.AWEENRAYEH_BASE_URL; else process.env.AWEENRAYEH_BASE_URL = keep.base;
  }
}

async function mapOffline() {
  const roadMap = require('../src/services/roadMap');
  const roads = require('../src/services/aweenRayeh');
  const keep = { key: process.env.AWEENRAYEH_API_KEY, pd: process.env.PALESTINE_DATA_BASE_URL };
  delete process.env.PALESTINE_DATA_BASE_URL;
  const quiet = console.error;
  console.error = () => {};
  const realNow = Date.now;
  let clock = realNow();
  Date.now = () => clock;

  const pd = (id, name, lat, lon, flow = 'unknown', age = 30) => ({ place_id: id, name, name_en: `en-${id}`, lat, lon, flow, age_minutes: age });

  try {
    // Names.
    check('names lose ال, hamza, brackets and words like حاجز', roadMap.normaliseName('حاجز الحمرا (الأغوار)') === roadMap.normaliseName('الحمرا') && roadMap.normaliseName('أريحا') === roadMap.normaliseName('اريحا'), roadMap.normaliseName('حاجز الحمرا (الأغوار)'));
    check('ة and ه are the same letter', roadMap.normaliseName('عطارة') === roadMap.normaliseName('عطاره'));

    // Merging.
    const points = [
      { id: 'pd-1', name: 'حوارة', lat: 32.1, lon: 35.2, state: 'unknown', ageMinutes: null },
      { id: 'pd-2', name: 'بيت إيبا', lat: 32.2, lon: 35.2, state: 'closed', ageMinutes: 20 },
      { id: 'pd-3', name: 'عين سينيا', lat: 32.0, lon: 35.2, state: 'open', ageMinutes: 5 },
    ];
    const rayeh = [
      { name: 'حاجز حوارة', entering: { status: { state: 'open', text: 'سالك' }, updatedAt: '2026-12-23T07:00:00' }, leaving: { status: { state: 'closed', text: 'مغلق' }, updatedAt: '2026-12-23T08:00:00' } },
      { name: 'عين سينيا', entering: { status: null, updatedAt: null }, leaving: { status: null, updatedAt: null } },
      { name: 'بيت ايبا', entering: { status: { state: 'open', text: 'سالك' } }, leaving: { status: null } },
      { name: 'بيت إيبا', entering: { status: { state: 'closed', text: 'مغلق' } }, leaving: { status: null } },
    ];
    const merged = roadMap.merge(points, rayeh);
    check('a matching name takes Aween Rayeh status, the worse direction, and both texts', merged[0].source === 'aweenrayeh' && merged[0].state === 'closed' && merged[0].entering === 'سالك' && merged[0].leaving === 'مغلق' && merged[0].updatedAt === '2026-12-23T08:00:00', JSON.stringify(merged[0]));
    check('a name that appears twice in Aween Rayeh is not used', merged[1].source === 'palestinedata' && merged[1].state === 'closed', JSON.stringify(merged[1]));
    check('a match without any status keeps Palestine Data', merged[2].source === 'palestinedata' && merged[2].state === 'open');

    // Fetching the West Bank piece by piece.
    const asked = [];
    roadMap.resetCache();
    roadMap.setFetch(async (url) => {
      asked.push(url);
      const u = new URL(url);
      const radius = Number(u.searchParams.get('radius_km'));
      if (u.searchParams.get('lat') === String(roadMap.AREAS[0][0]) && radius === 15) {
        // The first area holds more than one page: it is asked again in four pieces.
        return reply(200, { counts: { in_radius: 60 }, results: [pd(1, 'حوارة', 32.1, 35.2, 'open', 12), pd(2, 'بيت إيبا', 32.2, 35.2, 'slow')] });
      }
      if (radius < 15) return reply(200, { counts: { in_radius: 1 }, results: [pd(3, 'زعترة', 32.15, 35.25, 'closed'), pd(1, 'حوارة', 32.1, 35.2, 'open', 12)] });
      return reply(200, { counts: { in_radius: 0 }, results: [{ place_id: 9, name: 'بلا موقع' }] });
    });
    delete process.env.AWEENRAYEH_API_KEY;
    roads.resetCache();
    let out = await roadMap.mapCheckpoints();
    check('the whole West Bank is asked, and a full area again in four pieces', asked.length === roadMap.AREAS.length + 4 && asked[0].startsWith('https://live-api.zaidlab.xyz/v2/checkpoints/nearby?') && asked[0].includes('limit=50'), `${asked.length} ${asked[0]}`);
    check('points are de-duplicated and rows without a position dropped', out.checkpoints.length === 3, JSON.stringify(out.checkpoints));
    const byId = Object.fromEntries(out.checkpoints.map((c) => [c.id, c]));
    check('flow words become states (slow counts as congested) with the age kept', byId['pd-1'].state === 'open' && byId['pd-1'].ageMinutes === 12 && byId['pd-2'].state === 'congested' && byId['pd-3'].state === 'closed', JSON.stringify(byId));
    check('without an Aween Rayeh key every point comes from Palestine Data', out.checkpoints.every((c) => c.source === 'palestinedata') && out.sources.aweenRayeh === null && out.stale === false);

    // The shared copy.
    const before = asked.length;
    out = await roadMap.mapCheckpoints();
    check('a second request within two minutes asks nobody', asked.length === before);
    clock += 3 * 60 * 1000;
    out = await roadMap.mapCheckpoints();
    check('after two minutes the old copy is served at once while a new one is fetched', out.checkpoints.length === 3 && out.stale === false && asked.length > before);
    await new Promise((r) => setTimeout(r, 20));

    // Failing source.
    clock += 15 * 60 * 1000;
    roadMap.setFetch(async () => { throw new Error('offline'); });
    out = await roadMap.mapCheckpoints();
    check('when the source fails a copy under 30 minutes old is served as stale', out.stale === true && out.checkpoints.length === 3, JSON.stringify(out).slice(0, 200));
    clock += 40 * 60 * 1000;
    let failed = null;
    try { await roadMap.mapCheckpoints(); } catch (err) { failed = err; }
    check('with no recent copy the failure is a MapDataError (503)', failed instanceof roadMap.MapDataError && failed.status === 503, String(failed));

    // A 429 is respected.
    roadMap.resetCache();
    let calls = 0;
    roadMap.setFetch(async () => { calls++; return reply(429, {}, { 'retry-after': '60' }); });
    failed = null;
    try { await roadMap.mapCheckpoints(); } catch (err) { failed = err; }
    try { await roadMap.mapCheckpoints(); } catch (_) {}
    check('after a 429 nothing is asked until Retry-After has passed', failed instanceof roadMap.MapDataError && calls === 1, `calls=${calls}`);
  } finally {
    console.error = quiet;
    Date.now = realNow;
    roadMap.setFetch(null);
    roadMap.resetCache();
    roads.resetCache();
    if (keep.key === undefined) delete process.env.AWEENRAYEH_API_KEY; else process.env.AWEENRAYEH_API_KEY = keep.key;
    if (keep.pd === undefined) delete process.env.PALESTINE_DATA_BASE_URL; else process.env.PALESTINE_DATA_BASE_URL = keep.pd;
  }
}

async function liveServer() {
  const response = await fetch(`${BASE}/roads/checkpoints`);
  const data = await response.json();
  check('the route is open to visitors and says the test server has no key', response.status === 200 && data.configured === false && Array.isArray(data.checkpoints), JSON.stringify(data));

  const map = await fetch(`${BASE}/roads/map`);
  const mapData = await map.json();
  check('the map route is open to visitors and answers 503 when Palestine Data cannot be reached', map.status === 503 && typeof mapData.error === 'string', `${map.status} ${JSON.stringify(mapData)}`);
}

(async () => {
  await offline();
  await mapOffline();
  // OFFLINE=1 runs only the checks above, which need neither the database nor the server.
  if (!process.env.OFFLINE) await liveServer();
  console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
  process.exit(failures ? 1 : 0);
})().catch((err) => {
  console.error(err);
  process.exit(1);
});
