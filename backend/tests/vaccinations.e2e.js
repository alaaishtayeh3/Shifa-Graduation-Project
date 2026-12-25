// Children and their vaccination schedule: ownership, validation and dose statuses.
// Run with the other suites on a throwaway database (see tests/run-all.js).
const path = require('path');
const ROOT = path.resolve(__dirname, '..');
require('dotenv').config({ path: path.join(ROOT, '.env') });
const pool = require('../src/config/db');
const { palestineNow } = require('../src/services/time');
const vaccines = require('../src/services/vaccines');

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

async function register(label) {
  const email = `${label}${tag}@test.local`;
  const response = await call('POST', '/auth/register', {
    body: { name: label, email, password: 'password123' },
  });
  if (response.status !== 201) throw new Error(`Could not create account: ${JSON.stringify(response)}`);
  users.push(email);
  return { ...response.data.user, token: response.data.token };
}

(async () => {
  const today = palestineNow().date;
  const owner = await register('vaxowner');
  const other = await register('vaxother');

  let response = await call('GET', '/children');
  check('the list needs a signed-in user', response.status === 401, JSON.stringify(response));

  response = await call('GET', '/children', { token: owner.token });
  check('a new account has no children', response.status === 200 && response.data.length === 0, JSON.stringify(response));

  // A child born 3 months ago: the birth doses are overdue, the 2-month ones too.
  const born = vaccines.addMonths(today, -3);
  response = await call('POST', '/children', { token: owner.token, body: { name: '  Lina ', birthDate: born, sex: 'female' } });
  const child = response.data;
  check('a child can be added', response.status === 201 && child.name === 'Lina' && child.birthDate === born, JSON.stringify(response));
  check('the summary counts the whole schedule', child.summary.total === 17 && child.summary.done === 0, JSON.stringify(child.summary));

  const invalid = [
    ['empty name', { name: ' ', birthDate: born }],
    ['bad date', { name: 'A', birthDate: '2026-13-40' }],
    ['future birth date', { name: 'A', birthDate: vaccines.addMonths(today, 1) }],
    ['older than 18', { name: 'A', birthDate: vaccines.addMonths(today, -12 * 19) }],
    ['unknown sex', { name: 'A', birthDate: born, sex: 'other' }],
  ];
  for (const [label, body] of invalid) {
    response = await call('POST', '/children', { token: owner.token, body });
    check(`${label} is rejected`, response.status === 400, JSON.stringify(response));
  }

  response = await call('GET', `/children/${child.id}/vaccinations`, { token: owner.token });
  const byCode = (code) => response.data.doses.find((d) => d.code === code);
  check('the schedule lists every dose with a due date', response.status === 200 && response.data.doses.length === 17 && response.data.doses.every((d) => d.dueDate), JSON.stringify(response.data?.summary));
  check('the reference schedule says it is not the official one', response.data.source.official === false && !!response.data.source.ar && !!response.data.source.en);
  check('a birth dose long past is overdue', byCode('bcg').status === 'overdue', byCode('bcg').status);
  check('a dose a month ago is overdue', byCode('penta-1').status === 'overdue' || byCode('penta-1').status === 'due', byCode('penta-1').status);
  check('a dose far ahead is upcoming', byCode('mmr-2').status === 'upcoming', byCode('mmr-2').status);

  response = await call('PUT', `/children/${child.id}/vaccinations/bcg`, { token: owner.token, body: { givenOn: vaccines.addMonths(today, -2), note: 'Clinic' } });
  check('a dose can be marked as given', response.status === 200 && response.data.dose.status === 'done' && response.data.dose.note === 'Clinic' && response.data.summary.done === 1, JSON.stringify(response));
  response = await call('PUT', `/children/${child.id}/vaccinations/bcg`, { token: owner.token, body: { givenOn: vaccines.addMonths(today, -1) } });
  check('marking it again updates the date', response.status === 200 && response.data.dose.givenOn === vaccines.addMonths(today, -1) && response.data.summary.done === 1, JSON.stringify(response));

  const badMarks = [
    ['unknown dose', 'nope', { givenOn: today }, 404],
    ['future date', 'bcg', { givenOn: vaccines.addMonths(today, 1) }, 400],
    ['before birth', 'bcg', { givenOn: vaccines.addMonths(born, -1) }, 400],
    ['malformed date', 'bcg', { givenOn: 'yesterday' }, 400],
    ['overlong note', 'bcg', { givenOn: today, note: 'x'.repeat(256) }, 400],
  ];
  for (const [label, code, body, status] of badMarks) {
    response = await call('PUT', `/children/${child.id}/vaccinations/${code}`, { token: owner.token, body });
    check(`${label} is rejected`, response.status === status, JSON.stringify(response));
  }

  // Someone else's child is invisible.
  for (const [method, route, body] of [
    ['GET', `/children/${child.id}/vaccinations`],
    ['PUT', `/children/${child.id}/vaccinations/bcg`, { givenOn: today }],
    ['DELETE', `/children/${child.id}/vaccinations/bcg`],
    ['DELETE', `/children/${child.id}`],
  ]) {
    response = await call(method, route, { token: other.token, body });
    check(`another user cannot ${method} ${route.replace(/\d+/, ':id')}`, response.status === 404, JSON.stringify(response));
  }
  response = await call('GET', '/children', { token: other.token });
  check('children are listed per user', response.status === 200 && response.data.length === 0, JSON.stringify(response));

  response = await call('DELETE', `/children/${child.id}/vaccinations/bcg`, { token: owner.token });
  const after = await call('GET', `/children/${child.id}/vaccinations`, { token: owner.token });
  check('"given" can be undone', response.status === 204 && after.data.summary.done === 0, JSON.stringify(after.data?.summary));

  // Alerts: an overdue dose for Lina, a dose due today for a newborn, nothing for someone else.
  const newborn = (await call('POST', '/children', { token: owner.token, body: { name: 'Sami', birthDate: today } })).data;
  response = await call('GET', '/alerts', { token: owner.token });
  const vaxAlerts = (response.data || []).filter((a) => a.type.startsWith('vaccine_'));
  const linaAlert = vaxAlerts.find((a) => a.childId === child.id);
  const samiAlert = vaxAlerts.find((a) => a.childId === newborn.id);
  check('alerts: one vaccine alert per child', response.status === 200 && vaxAlerts.length === 2, JSON.stringify(vaxAlerts));
  check('alerts: overdue doses are a warning with a count and the first vaccine',
    linaAlert && linaAlert.type === 'vaccine_overdue' && linaAlert.severity === 'warning' && linaAlert.childName === 'Lina'
      && linaAlert.overdueCount >= 1 && !!linaAlert.vaccine.ar && !!linaAlert.vaccine.en, JSON.stringify(linaAlert));
  check('alerts: a dose due today is info with its date',
    samiAlert && samiAlert.type === 'vaccine_due' && samiAlert.severity === 'info' && samiAlert.dueDate === today && samiAlert.daysLeft === 0,
    JSON.stringify(samiAlert));
  response = await call('GET', '/alerts', { token: other.token });
  check('alerts: vaccine alerts are per user', response.status === 200 && !response.data.some((a) => a.type.startsWith('vaccine_')), JSON.stringify(response.data));
  await call('DELETE', `/children/${newborn.id}`, { token: owner.token });

  // The vaccine assistant (demo mode on the test server, see run-all.js).
  const ask = (token, id, text, extra = {}) =>
    call('POST', `/children/${id}/assistant`, { token, body: { messages: [{ role: 'user', content: text }], ...extra } });
  response = await ask(owner.token, child.id, 'ما التطعيم القادم؟');
  check('assistant: the owner gets an answer (demo here)', response.status === 200 && response.data.demo === true && typeof response.data.reply === 'string', JSON.stringify(response));
  response = await ask(other.token, child.id, 'ما التطعيم القادم؟');
  check('assistant: another user cannot ask about this child', response.status === 404, JSON.stringify(response));
  response = await call('POST', `/children/${child.id}/assistant`, { body: { messages: [{ role: 'user', content: 'x' }] } });
  check('assistant: signed-out is refused', response.status === 401, JSON.stringify(response));
  response = await call('POST', `/children/${child.id}/assistant`, { token: owner.token, body: { messages: [] } });
  check('assistant: an empty conversation is a 400', response.status === 400, JSON.stringify(response));
  response = await ask(owner.token, child.id, 'بعد التطعيم صار عنده تورم الوجه');
  check('assistant: an emergency gets the 101 card', response.status === 200 && response.data.emergency === true && /101/.test(response.data.reply), JSON.stringify(response));

  // What the model would be told: the schedule and statuses, never the child's name.
  {
    const va = require('../src/services/vaccineAssistant');
    const doses = vaccines.buildDoses({ birthDate: born, given: new Map([['bcg', { givenOn: born, note: null }]]), today });
    const extra = va.buildContext({ child: { name: 'Lina', birthDate: born, sex: 'female' }, doses, today, source: vaccines.source });
    check('assistant context: no child name', !/Lina/.test(extra));
    check('assistant context: age, sex and statuses are there', /a girl, 3 months old/.test(extra) && /OVERDUE/.test(extra) && /BCG.*given on/.test(extra), extra.slice(-600));
    check('assistant context: the schedule is flagged as not official', /NOT the official Palestinian/.test(extra));
    check('assistant context: no doses of medicine', /Never give a dose of any fever or pain medicine/.test(extra));
    check('assistant: age in months', va.ageInMonths('2025-03-15', '2026-12-23') === 21 && va.ageInMonths('2026-11-24', '2026-12-23') === 0);
    // The context reaches the model's instructions.
    const ai = require('../src/services/healthAssistant');
    const keep = { k: process.env.GEMINI_API_KEY, p: process.env.AI_PROVIDER, m: process.env.GEMINI_MODEL, f: process.env.GEMINI_FALLBACK_MODELS };
    process.env.GEMINI_API_KEY = 'test-key';
    delete process.env.AI_PROVIDER;
    let seen = null;
    ai.setFetch(async (url, options) => { seen = JSON.parse(options.body); return { ok: true, status: 200, json: async () => ({ candidates: [{ content: { parts: [{ text: 'الجرعة القادمة...' }] } }] }) }; });
    try {
      const out = await ai.reply({ messages: [{ role: 'user', content: 'ما التالي؟' }], language: 'ar', extra });
      const system = seen.systemInstruction.parts[0].text;
      check('assistant: the child context is added to the instructions', out.reply === 'الجرعة القادمة...' && system.includes('Shifa vaccine assistant') && system.includes('Never give a dose, an amount'), system.slice(0, 80));
    } finally {
      ai.setFetch(null);
      for (const [name, v] of [['GEMINI_API_KEY', keep.k], ['AI_PROVIDER', keep.p], ['GEMINI_MODEL', keep.m], ['GEMINI_FALLBACK_MODELS', keep.f]]) {
        if (v === undefined) delete process.env[name]; else process.env[name] = v;
      }
    }
  }

  // A limit keeps one account from filling the table.
  for (let i = 0; i < 9; i++) await call('POST', '/children', { token: owner.token, body: { name: `Kid ${i}`, birthDate: born } });
  response = await call('POST', '/children', { token: owner.token, body: { name: 'One too many', birthDate: born } });
  check('there is a limit of ten children', response.status === 409, JSON.stringify(response));

  response = await call('DELETE', `/children/${child.id}`, { token: owner.token });
  const [records] = await pool.query('SELECT COUNT(*) AS n FROM child_vaccinations WHERE child_id = ?', [child.id]);
  check('deleting a child removes it and its records', response.status === 204 && records[0].n === 0, JSON.stringify(records));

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
