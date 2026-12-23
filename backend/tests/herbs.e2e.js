// Herb check: a medicine's official label searched for herbs by name, against a fake openFDA.
// Run with the other suites on a throwaway database (see tests/run-all.js), where the AI
// assistant runs in demo mode.
const nodePath = require('path');
const ROOT = nodePath.resolve(__dirname, '..');
require('dotenv').config({ path: nodePath.join(ROOT, '.env') });
const http = require('http');
const { spawn } = require('child_process');
const pool = require('../src/config/db');
const herbs = require('../src/services/herbs');

const FDA_PORT = 4102;
const API_PORT = 3102;
const BASE = `http://127.0.0.1:${API_PORT}/api`;
const tag = Math.floor(Math.random() * 1e9);
const ids = [];
let failures = 0;
let total = 0;

function check(name, ok, extra = '') {
  total++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${ok ? '' : '  -> ' + extra}`);
  if (!ok) failures++;
}

const warfarin = {
  set_id: 'warf-1',
  effective_time: '20240101',
  openfda: { generic_name: ['WARFARIN SODIUM'] },
  boxed_warning: ['WARNING: BLEEDING RISK. Warfarin can cause major or fatal bleeding.'],
  drug_interactions: [
    '7.3 Botanical (Herbal) Products Exercise caution when botanical (herbal) products are taken concomitantly. Some botanicals may cause bleeding events when taken alone (e.g., garlic and Ginkgo biloba). Conversely, some botanicals may decrease the effects of warfarin (e.g., co-enzyme Q10, St. John’s wort, ginseng).',
  ],
  warnings: ['Avoid drastic changes in diet, such as eating large amounts of green leafy vegetables.'],
  indications_and_usage: ['Prophylaxis of venous thrombosis. Ginger is not mentioned in this field on purpose.'],
};

const fda = http.createServer((req, res) => {
  const search = new URL(req.url, 'http://x').searchParams.get('search') || '';
  const send = (status, body) => {
    res.writeHead(status, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify(body));
  };
  if (search.includes('"warfarin"')) return send(200, { results: [warfarin] });
  return send(404, { error: { code: 'NOT_FOUND' } });
});

async function call(method, path, { body, token } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body) headers['Content-Type'] = 'application/json';
  const res = await fetch(BASE + path, { method, headers, body: body ? JSON.stringify(body) : undefined });
  return { status: res.status, data: await res.json().catch(() => null) };
}

async function waitForApi() {
  for (let i = 0; i < 40; i++) {
    try {
      if ((await fetch(`${BASE}/health`)).ok) return;
    } catch (_) {
      // not up yet
    }
    await new Promise((r) => setTimeout(r, 250));
  }
  throw new Error('test API did not start');
}

(async () => {
  // The sentence splitter keeps "St. John's wort" and "e.g." in one sentence.
  const split = herbs.sentencesOf('Avoid St. John’s wort (e.g. teas). Next one.');
  check('abbreviations do not end a sentence', split.length === 2 && split[0].includes('John’s wort'), JSON.stringify(split));

  await new Promise((r) => fda.listen(FDA_PORT, '127.0.0.1', r));
  const api = spawn(process.execPath, ['src/server.js'], {
    cwd: ROOT,
    env: { ...process.env, PORT: String(API_PORT), OPENFDA_BASE_URL: `http://127.0.0.1:${FDA_PORT}`, OPENFDA_TIMEOUT_MS: '500', AI_PROVIDER: 'demo' },
    stdio: 'ignore',
  });
  try {
    await waitForApi();
    const reg = await call('POST', '/auth/register', { body: { name: 'herbs', email: `herbs${tag}@test.local`, password: 'password123' } });
    ids.push(reg.data.user.id);
    const T = reg.data.token;
    const check2 = (body) => call('POST', '/assistant/herbs', { token: T, body });

    let r = await call('GET', '/assistant/herbs');
    check('the herb list needs a sign-in', r.status === 401, r.status);
    r = await call('GET', '/assistant/herbs', { token: T });
    check('the herb list has Arabic and English names', r.status === 200 && r.data.length === herbs.HERBS.length
      && r.data.every((h) => h.id && h.ar && h.en && !h.terms), JSON.stringify(r.data[0]));

    r = await check2({ name: 'warfarin', herbs: [] });
    check('no herbs -> 400', r.status === 400, r.status);
    r = await check2({ name: 'warfarin', herbs: ['magic_root'] });
    check('an unknown herb -> 400', r.status === 400, r.status);
    r = await check2({ name: 'warfarin', herbs: herbs.HERBS.slice(0, 9).map((h) => h.id) });
    check('more than 8 herbs -> 400', r.status === 400, r.status);
    r = await check2({ name: 'nolabel', herbs: ['ginkgo'] });
    check('a medicine without a label -> 404', r.status === 404, r.status);

    r = await check2({ name: 'warfarin', herbs: ['ginkgo', 'garlic', 'st_johns_wort', 'ginseng', 'ginger', 'turmeric'] });
    const by = Object.fromEntries((r.data?.results || []).map((x) => [x.herb.id, x]));
    check('the check answers with the source', r.status === 200 && r.data.source.name.includes('FDA') && r.data.medicine.searchedAs === 'warfarin', JSON.stringify(r.data));
    check('herbs named in the interactions section are found with the sentence',
      by.ginkgo.mentioned && by.garlic.mentioned && by.ginkgo.mentions[0].section === 'Drug interactions'
      && by.ginkgo.mentions[0].text.includes('Ginkgo biloba'), JSON.stringify(by.ginkgo));
    check('St. John’s wort is found despite the abbreviation and curly quote', by.st_johns_wort.mentioned && by.ginseng.mentioned, JSON.stringify(by.st_johns_wort));
    check('a herb only named in a section that is not searched stays not mentioned', !by.ginger.mentioned && !by.turmeric.mentioned, JSON.stringify(by.ginger));
    check('the sections searched are listed', r.data.searchedSections.includes('Boxed warning') && !r.data.searchedSections.includes('Indications'), JSON.stringify(r.data.searchedSections));
    check('sentences about herbal products in general are returned', r.data.general.length >= 1 && /botanical/i.test(r.data.general[0].text), JSON.stringify(r.data.general));
    check('no explanation unless asked', !('explanation' in r.data), JSON.stringify(r.data.explanation));

    r = await check2({ name: 'warfarin', herbs: ['ginkgo'], explain: true });
    check('without the AI set up the explanation says only the label is shown', r.status === 200 && r.data.explanation === null
      && /not set up/.test(r.data.explanationNote), JSON.stringify(r.data));
    r = await check2({ name: 'warfarin', herbs: ['ginger'], explain: true });
    check('nothing found: no explanation is attempted', r.status === 200 && !('explanation' in r.data), JSON.stringify(r.data));

    const brief = herbs.explainBrief('warfarin', herbs.checkLabel(warfarin, ['ginkgo', 'ginger']), 'ar');
    check('the AI brief carries only the found sentences and forbids adding risks',
      brief.includes('Ginkgo biloba') && !brief.includes('"herb":"Ginger"') && /Do not add/.test(brief) && /No doses/.test(brief), brief);

    console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
    process.exitCode = failures ? 1 : 0;
  } finally {
    api.kill();
    fda.close();
  }
})()
  .catch((e) => {
    console.error(e);
    process.exitCode = 1;
  })
  .finally(async () => {
    if (ids.length) await pool.query('DELETE FROM users WHERE id IN (?)', [ids]);
    await pool.end();
  });
