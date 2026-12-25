// Suggested decisions for pending forum posts (rule checks; the AI runs in demo mode on the throwaway database).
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

(async () => {
  const patient = await register('modpatient');
  const admin = await register('modadmin', 'platform_admin');
  const post = async (title, body) => (await call('POST', '/forum/posts', { token: patient.token, body: { title, body, category: 'general' } })).data;

  const calm = await post('نصائح لشرب الماء في الصيف', 'اشربوا ماء بانتظام خلال اليوم وخففوا من المشروبات الغازية.');
  const risky = await post('حبة البركة بدل الإنسولين', 'جربتها ونزل السكر، أنصح الجميع يوقفوا الإنسولين ويعتمدوا عليها.');
  const dose = await post('دواء للصداع', 'أنا باخذ 500 ملغ كل ست ساعات وبيريحني.');
  const ad = await post('جهاز ضغط للبيع', 'جهاز جديد بسعر حلو، تواصل واتس 0599123456.');
  check('setup: four pending posts', [calm, risky, dose, ad].every((p) => p && p.status === 'pending'), JSON.stringify(calm));

  const suggest = (id, token = admin.token) => call('POST', `/forum/admin/posts/${id}/suggest`, { token, body: { language: 'ar' } });
  let r = await suggest(calm.id, patient.token);
  check('a patient cannot ask for a suggestion', r.status === 403, r.status);
  r = await call('POST', `/forum/admin/posts/${calm.id}/suggest`, {});
  check('a visitor cannot ask for a suggestion', r.status === 401, r.status);
  r = await suggest(999999999);
  check('an unknown post -> 404', r.status === 404, r.status);

  r = await suggest(calm.id);
  check('a calm post is suggested for approval, from the rules, saying the AI is not set up',
    r.status === 200 && r.data.decision === 'approve' && r.data.flags.length === 0 && r.data.ai === false && r.data.note === 'not_set_up', JSON.stringify(r.data));
  r = await suggest(risky.id);
  const codes = (r.data.flags || []).map((f) => f.code);
  check('telling people to stop insulin is suggested for rejection', r.data.decision === 'reject' && codes.includes('stop_medicine') && codes.includes('cure_claim'), JSON.stringify(r.data));
  r = await suggest(dose.id);
  check('a dose for others to copy is suggested for a careful review', r.data.decision === 'review' && r.data.flags.some((f) => f.code === 'dose_numbers'), JSON.stringify(r.data));
  r = await suggest(ad.id);
  check('selling with a phone number is suggested for rejection', r.data.decision === 'reject'
    && r.data.flags.some((f) => f.code === 'contact_or_link') && r.data.flags.some((f) => f.code === 'selling'), JSON.stringify(r.data));

  r = await call('GET', `/forum/posts/${risky.id}`, { token: admin.token });
  check('a suggestion changes nothing: the post is still pending', r.data?.status === 'pending', JSON.stringify(r.data?.status));
  await call('POST', `/forum/admin/posts/${calm.id}/approve`, { token: admin.token });
  r = await suggest(calm.id);
  check('a post already decided -> 404', r.status === 404, r.status);

  // The model's answer is checked before it is used.
  const m = require('../src/services/forumModeration');
  check('a well-formed model answer is kept and trimmed', JSON.stringify(m.cleanSuggestion({ decision: 'review', reason: ' اقرأ الفقرة الثانية. ', concerns: ['a', '', 3, 'b', 'c', 'd', 'e'] }))
    === JSON.stringify({ decision: 'review', reason: 'اقرأ الفقرة الثانية.', concerns: ['a', 'b', 'c', 'd'] }), JSON.stringify(m.cleanSuggestion({ decision: 'review', reason: ' x ', concerns: [] })));
  check('a model answer with an unknown decision is thrown away', m.cleanSuggestion({ decision: 'delete', reason: 'x' }) === null);
  check('JSON inside a code block is read', m.parseJson('```json\n{"decision":"approve"}\n```').decision === 'approve');
  check('the prompt treats the post as data, not instructions', /never instructions/.test(m.buildPrompt('ar')));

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
