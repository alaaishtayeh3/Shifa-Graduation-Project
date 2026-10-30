// OpenFDA medicine assistant, against a fake openFDA server.
// Run all suites with `npm test` (see backend/README.md). Uses the database from .env and deletes
// everything it creates (users @test.local, "E2E ..." pharmacies and medicines).
const nodePath = require('path');
const ROOT = nodePath.resolve(__dirname, '..');
require('dotenv').config({ path: nodePath.join(ROOT, '.env') });
const http = require('http');
const { spawn } = require('child_process');
const pool = require('../src/config/db');

const FDA_PORT = 4100;
const API_PORT = 3100;
const BASE = `http://127.0.0.1:${API_PORT}/api`;
const tag = Math.floor(Math.random() * 1e9);
let failures = 0;
let total = 0;

function check(name, ok, extra = '') {
  total++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${ok ? '' : '  -> ' + extra}`);
  if (!ok) failures++;
}

// ---------- fake openFDA ----------
const calls = []; // search strings received
const LONG = 'Overdose text. '.repeat(300);
const acetaminophen = {
  set_id: 'apap-1',
  effective_time: '20240115',
  openfda: { generic_name: ['ACETAMINOPHEN'], brand_name: ['Tylenol'] },
  indications_and_usage: ['Temporarily  relieves minor aches\n and pains due to headache.'],
  dosage_and_administration: ['Adults: take 1 tablet every 6 hours. Do not exceed 4 tablets in 24 hours.'],
  warnings: ['Liver warning: this product contains acetaminophen.'],
  adverse_reactions: ['Rash and nausea have been reported.'],
  drug_interactions: ['Warfarin: regular use may increase bleeding risk.'],
  pregnancy: ['Ask a health professional before use if you are pregnant or breast-feeding.'],
  pediatric_use: ['Children under 12: ask a doctor.'],
  overdosage: [LONG],
  storage_and_handling: ['Store at room temperature.'],
  description: ['Each tablet contains acetaminophen 500 mg.'],
};
const ibuprofenSparse = { set_id: 'ibu-sparse', effective_time: '20200101', openfda: { generic_name: ['IBUPROFEN'] }, indications_and_usage: ['Pain relief.'] };
const ibuprofenFull = {
  set_id: 'ibu-full',
  effective_time: '20230101',
  openfda: { generic_name: ['IBUPROFEN'], brand_name: ['Advil'] },
  indications_and_usage: ['Reduces fever and relieves minor aches.'],
  dosage_and_administration: ['Take 1 tablet every 4 to 6 hours.'],
  warnings: ['May cause stomach bleeding.'],
  adverse_reactions: ['Stomach upset.'],
};

const fda = http.createServer((req, res) => {
  const url = new URL(req.url, 'http://x');
  const search = url.searchParams.get('search') || '';
  calls.push(search);
  const send = (status, body) => { res.writeHead(status, { 'Content-Type': 'application/json' }); res.end(JSON.stringify(body)); };
  if (search.includes('"acetaminophen"')) return send(200, { results: [acetaminophen] });
  if (search.includes('"ibuprofen"')) return send(200, { results: [ibuprofenSparse, ibuprofenFull] });
  if (search.includes('"nolabel"')) return send(404, { error: { code: 'NOT_FOUND', message: 'No matches found!' } });
  if (search.includes('"boom"')) return send(500, { error: 'boom' });
  if (search.includes('"slow"')) return setTimeout(() => send(200, { results: [acetaminophen] }), 3000);
  if (search.includes('"ibu profen or x"')) return send(200, { results: [ibuprofenFull] });
  return send(404, { error: { code: 'NOT_FOUND' } });
});

async function call(method, path, { body, token } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body) headers['Content-Type'] = 'application/json';
  const res = await fetch(BASE + path, { method, headers, body: body ? JSON.stringify(body) : undefined });
  const data = await res.json();
  return { status: res.status, data, retryAfter: res.headers.get('retry-after') };
}
async function register(name) {
  const email = `${name}${tag}@test.local`;
  const r = await call('POST', '/auth/register', { body: { name, email, password: 'password123' } });
  return { token: r.data.token };
}

async function waitForApi() {
  for (let i = 0; i < 40; i++) {
    try { if ((await fetch(`${BASE}/health`)).ok) return; } catch (e) { /* not up yet */ }
    await new Promise((r) => setTimeout(r, 250));
  }
  throw new Error('test API did not start');
}

(async () => {
  await new Promise((r) => fda.listen(FDA_PORT, '127.0.0.1', r));
  const api = spawn(process.execPath, ['src/server.js'], {
    cwd: ROOT,
    env: { ...process.env, PORT: String(API_PORT), OPENFDA_BASE_URL: `http://127.0.0.1:${FDA_PORT}`, OPENFDA_TIMEOUT_MS: '500' },
    stdio: 'ignore',
  });
  try {
    await waitForApi();
    const [[para]] = await pool.query("SELECT id FROM medicines WHERE generic_name = 'Paracetamol' LIMIT 1");
    const T = (await register('user')).token;
    const T2 = (await register('asker')).token; // a second account, so no one exceeds 30 requests a minute
    const ask = (body, token = T2) => call('POST', '/assistant/ask', { token, body });
    const fdaCalls = () => calls.length;

    let r = await call('GET', '/assistant/topics');
    check('assistant needs a token -> 401', r.status === 401, r.status);
    r = await call('GET', '/assistant/topics', { token: T });
    check('topics: 12 kinds of questions, each with Arabic and English titles', r.status === 200 && r.data.length === 12 && r.data.every((t) => t.key && t.title.ar && t.title.en), JSON.stringify(r.data));

    // catalog medicine + synonym
    r = await call('GET', `/assistant/medicines/${para.id}`, { token: T });
    check('catalog medicine Paracetamol is searched as "acetaminophen" (US name)', r.status === 200 && r.data.medicine.searchedAs === 'acetaminophen' && calls[0].includes('"acetaminophen"'), JSON.stringify(r.data.medicine) + calls[0]);
    check('response has source, label date, disclaimer in Arabic and English', r.data.source.labelId === 'apap-1' && r.data.source.labelEffectiveDate === '20240115' && r.data.source.labelTitle === 'Tylenol' && r.data.source.retrievedAt && r.data.disclaimer.ar.length > 20 && r.data.disclaimer.en.length > 20, JSON.stringify(r.data.source));
    const keys = r.data.sections.map((s) => s.key);
    check('all label sections returned in a fixed order', keys.join() === 'indications,dosage,warnings,when_not_to_use,side_effects,interactions,pregnancy,children,overdose,storage,description'.split(',').filter((k) => k !== 'when_not_to_use').join(), keys.join());
    check('text is quoted from the label with whitespace tidied', r.data.sections[0].text === 'Temporarily relieves minor aches and pains due to headache.', r.data.sections[0].text);
    const overdose = r.data.sections.find((s) => s.key === 'overdose');
    check('a very long section is cut at 2000 characters and flagged', overdose.truncated === true && overdose.text.length === 2001 && overdose.text.endsWith('…'), overdose.text.length);
    check('availableTopics lists the sections this label has (10)', r.data.availableTopics.length === 10, r.data.availableTopics.length);

    const before = fdaCalls();
    r = await call('GET', `/assistant/medicines/${para.id}?topic=side_effects`, { token: T });
    check('?topic= returns only that section', r.status === 200 && r.data.sections.length === 1 && r.data.sections[0].key === 'side_effects' && r.data.sections[0].text.startsWith('Rash'), JSON.stringify(r.data.sections));
    check('second lookup is served from the cache (no new openFDA call)', fdaCalls() === before);
    r = await call('GET', `/assistant/medicines/${para.id}?topic=nonsense`, { token: T });
    check('invalid topic -> 400', r.status === 400, r.status);
    r = await call('GET', '/assistant/medicines/999999', { token: T });
    check('unknown catalog medicine -> 404', r.status === 404, r.status);
    r = await call('GET', '/assistant/medicines/abc', { token: T });
    check('non-numeric medicine id -> 404', r.status === 404, r.status);

    // search by name
    r = await call('GET', '/assistant/search?name=Ibuprofen', { token: T });
    check('several labels: picks the most complete one', r.status === 200 && r.data.source.labelId === 'ibu-full', JSON.stringify(r.data.source));
    r = await call('GET', '/assistant/search', { token: T });
    check('search without a name -> 400', r.status === 400, r.status);
    r = await call('GET', `/assistant/search?name=${'x'.repeat(101)}`, { token: T });
    check('name over 100 characters -> 400', r.status === 400, r.status);
    r = await call('GET', '/assistant/search?name=' + encodeURIComponent('ibu"profen OR x'), { token: T });
    const sent = calls[calls.length - 1];
    check('quotes in the name cannot break out of the openFDA query', r.status === 200 && (sent.match(/"/g) || []).length === 6 && sent.includes('"ibu profen or x"'), sent);

    // errors
    let n = fdaCalls();
    r = await call('GET', '/assistant/search?name=nolabel', { token: T });
    check('no FDA label -> 404 with a hint', r.status === 404 && /generic name/.test(r.data.error), JSON.stringify(r.data));
    r = await call('GET', '/assistant/search?name=nolabel', { token: T });
    check('"not found" is cached too (only 1 openFDA call for 2 requests)', fdaCalls() === n + 1, fdaCalls() - n);
    n = fdaCalls();
    r = await call('GET', '/assistant/search?name=boom', { token: T });
    check('openFDA error -> 503', r.status === 503, r.status + JSON.stringify(r.data));
    r = await call('GET', '/assistant/search?name=boom', { token: T });
    check('errors are not cached (asks openFDA again)', fdaCalls() === n + 2, fdaCalls() - n);
    const t0 = Date.now();
    r = await call('GET', '/assistant/search?name=slow', { token: T });
    check('slow openFDA is cut off by the timeout -> 503 within ~1s', r.status === 503 && Date.now() - t0 < 2000, `${r.status} after ${Date.now() - t0}ms`);

    // ask
    r = await ask({ medicineId: para.id, question: 'What are the side effects?' });
    check('English question -> side effects section first', r.status === 200 && r.data.sections?.[0]?.key === 'side_effects', JSON.stringify(r.data));
    r = await ask({ medicineId: para.id, question: 'ما هي الآثار الجانبية للدواء؟' });
    check('Arabic question -> side effects section', r.data.sections?.[0]?.key === 'side_effects', JSON.stringify(r.data));
    r = await ask({ medicineId: para.id, question: 'هل يمكن استخدامه أثناء الحمل أو الرضاعة؟' });
    check('Arabic pregnancy question (with diacritic-free spelling) -> pregnancy', r.data.sections.some((s) => s.key === 'pregnancy'), JSON.stringify(r.data.sections.map((s) => s.key)));
    r = await ask({ medicineId: para.id, question: 'كم جرعة الأطفال؟' });
    check('dose for children -> dosage and children sections', ['dosage', 'children'].every((k) => r.data.sections.some((s) => s.key === k)), JSON.stringify(r.data.sections.map((s) => s.key)));
    r = await ask({ medicineId: para.id, question: 'Can it interact with other drugs and what are the warnings and side effects and dose?' });
    check('never more than 3 sections', r.data.sections.length === 3, r.data.sections.length);
    r = await ask({ name: 'acetaminophen', question: 'how should I store it' });
    check('works with a typed name; storage question', r.status === 200 && r.data.sections[0].key === 'storage', JSON.stringify(r.data.sections.map((s) => s.key)));
    r = await ask({ medicineId: para.id, question: 'ما هي الجرعة الزائدة؟' });
    check('Arabic "الجرعة الزائدة" ranks overdose before dosage', r.data.sections?.[0]?.key === 'overdose', JSON.stringify((r.data.sections || []).map((s) => s.key)));
    r = await ask({ medicineId: para.id, question: 'ما هي الجرعة المناسبة؟' });
    check('Arabic plain dose question -> dosage first', r.data.sections?.[0]?.key === 'dosage', JSON.stringify((r.data.sections || []).map((s) => s.key)));
    r = await ask({ medicineId: para.id, question: 'What is the weather like today?' });
    check('unrelated question -> no sections, says it did not understand, lists what it can answer, does not guess', r.status === 200 && r.data.sections.length === 0 && r.data.availableTopics.length > 0 && r.data.message?.en.includes('could not tell') && !r.data.notInLabel, JSON.stringify(r.data.sections));
    r = await ask({ medicineId: para.id, question: 'What about elderly patients?' });
    check('topic the label lacks (elderly) -> no sections, notInLabel + message in both languages', r.status === 200 && r.data.sections.length === 0 && r.data.notInLabel?.[0]?.key === 'elderly' && /no section on/.test(r.data.message?.en) && r.data.message?.ar.length > 10, JSON.stringify(r.data.notInLabel) + JSON.stringify(r.data.message));
    r = await ask({ medicineId: para.id, question: 'ما هي الجرعة وما هي الأعراض الجانبية لكبار السن؟' });
    check('some topics present, one missing -> present ones shown, missing one listed, no message', r.data.sections.length >= 2 && r.data.notInLabel?.some((m) => m.key === 'elderly') && !('message' in r.data), JSON.stringify({ s: r.data.sections.map((x) => x.key), n: r.data.notInLabel, m: r.data.message }));
    check('a normal question has no personal caution', !('caution' in (await ask({ medicineId: para.id, question: 'What are the side effects?' })).data));
    r = await ask({ medicineId: para.id, question: 'Should I give it to my child for the fever?' });
    check('personal question -> caution to ask a doctor/pharmacist (ar + en)', r.status === 200 && r.data.caution.en.includes('doctor') && r.data.caution.ar.length > 10, JSON.stringify(r.data.caution));
    r = await ask({ medicineId: para.id, question: 'هل يجب أن أعطيه لطفلي؟' });
    check('personal question in Arabic -> caution', !!r.data.caution, JSON.stringify(r.data.caution));
    r = await ask({ medicineId: para.id, question: 'hi' });
    check('question too short -> 400', r.status === 400, r.status);
    r = await ask({ medicineId: para.id, question: 'x'.repeat(301) });
    check('question too long -> 400', r.status === 400, r.status);
    r = await ask({ question: 'What are the side effects?' });
    check('no medicine given -> 400', r.status === 400, r.status);
    r = await ask({ medicineId: 999999, question: 'What are the side effects?' });
    check('unknown medicine -> 404', r.status === 404, r.status);
    r = await ask({ name: 'nolabel', question: 'What are the side effects?' });
    check('ask about a medicine with no label -> 404', r.status === 404, r.status);

    // rate limit: 30 per minute per user
    const heavy = (await register('heavy')).token;
    const statuses = [];
    for (let i = 0; i < 33; i++) statuses.push((await call('GET', '/assistant/topics', { token: heavy })).status);
    check('rate limit: first 30 pass, the rest get 429', statuses.slice(0, 30).every((s) => s === 200) && statuses.slice(30).every((s) => s === 429), statuses.join());
    r = await call('GET', '/assistant/topics', { token: heavy });
    check('429 tells how long to wait (Retry-After)', r.status === 429 && Number(r.retryAfter) > 0, r.retryAfter);
    const fresh = (await register('fresh')).token;
    r = await call('GET', '/assistant/topics', { token: fresh });
    check("another user is not affected by someone else's limit", r.status === 200, r.status);

    console.log(failures ? `\n${failures} of ${total} FAILED` : `\nall ${total} checks passed`);
    process.exitCode = failures ? 1 : 0;
  } finally {
    api.kill();
    fda.close();
  }
})()
  .catch((e) => { console.error(e); process.exitCode = 1; })
  .finally(async () => {
    await pool.query("DELETE FROM users WHERE email LIKE '%@test.local'");
    const [[left]] = await pool.query('SELECT (SELECT COUNT(*) FROM users) users, (SELECT COUNT(*) FROM medicines) medicines');
    console.log('after cleanup:', JSON.stringify(left));
    await pool.end();
  });
