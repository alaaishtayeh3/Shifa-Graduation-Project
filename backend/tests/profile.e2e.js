// Patient profile API validation and ownership checks.
// Run through `npm test -- profile` against the isolated test database configured by the caller.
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
    // Leave non-JSON responses as null so the assertion reports the status too.
  }
  return { status: response.status, data };
}

async function register(label) {
  const email = `${label}${tag}@test.local`;
  const result = await call('POST', '/auth/register', {
    body: { name: label, email, password: 'password123' },
  });
  if (result.status !== 201) throw new Error(`Could not create test account: ${JSON.stringify(result)}`);
  users.push(email);
  return { ...result.data.user, token: result.data.token };
}

(async () => {
  const unauthenticatedGet = await call('GET', '/profile');
  check('profile read requires authentication', unauthenticatedGet.status === 401, JSON.stringify(unauthenticatedGet));
  const unauthenticatedPatch = await call('PATCH', '/profile', { body: { name: 'No token' } });
  check('profile update requires authentication', unauthenticatedPatch.status === 401, JSON.stringify(unauthenticatedPatch));

  const patient = await register('profile-patient-');
  const other = await register('profile-other-');

  let response = await call('GET', '/profile', { token: patient.token });
  check(
    'profile read returns current account fields without sensitive data',
    response.status === 200 &&
      response.data.id === patient.id &&
      response.data.name === patient.name &&
      response.data.email === patient.email &&
      response.data.role === 'patient' &&
      response.data.phone === null &&
      response.data.dateOfBirth === null &&
      response.data.avatarUrl === null &&
      !Object.keys(response.data).some((key) => /password|hash|secret|token/i.test(key)),
    JSON.stringify(response),
  );

  response = await call('PATCH', '/profile', {
    token: patient.token,
    body: {
      name: '  Patient Updated  ',
      phone: '+970 599 123 456',
      dateOfBirth: '1998-04-23',
      avatarUrl: 'https://images.example.test/patient.png',
    },
  });
  check(
    'profile update accepts supported fields and normalizes whitespace',
    response.status === 200 &&
      response.data.name === 'Patient Updated' &&
      response.data.phone === '+970 599 123 456' &&
      response.data.dateOfBirth === '1998-04-23' &&
      response.data.avatarUrl === 'https://images.example.test/patient.png',
    JSON.stringify(response),
  );

  response = await call('PATCH', '/profile', {
    token: patient.token,
    body: { name: 'Patient Updated' },
  });
  check(
    'PATCH with the existing name succeeds and returns the current profile',
    response.status === 200 &&
      response.data.id === patient.id &&
      response.data.name === 'Patient Updated' &&
      response.data.phone === '+970 599 123 456',
    JSON.stringify(response),
  );
  response = await call('PATCH', '/profile', {
    token: patient.token,
    body: { phone: '+970 599 123 456' },
  });
  check(
    'PATCH with the existing phone succeeds and returns the current profile',
    response.status === 200 &&
      response.data.id === patient.id &&
      response.data.name === 'Patient Updated' &&
      response.data.phone === '+970 599 123 456',
    JSON.stringify(response),
  );

  response = await call('PATCH', '/profile', {
    token: patient.token,
    body: { phone: null },
  });
  check(
    'partial patch preserves omitted fields and null clears an optional field',
    response.status === 200 &&
      response.data.name === 'Patient Updated' &&
      response.data.phone === null &&
      response.data.dateOfBirth === '1998-04-23',
    JSON.stringify(response),
  );
  response = await call('PATCH', '/profile', {
    token: patient.token,
    body: { dateOfBirth: '', avatarUrl: null },
  });
  check(
    'empty and null values clear optional date and avatar fields',
    response.status === 200 && response.data.dateOfBirth === null && response.data.avatarUrl === null,
    JSON.stringify(response),
  );

  response = await call('GET', '/profile?userId=' + other.id, { token: patient.token });
  check('query userId cannot change the selected profile', response.status === 200 && response.data.id === patient.id, JSON.stringify(response));
  response = await call('PATCH', '/profile', {
    token: patient.token,
    body: { userId: other.id, name: 'Impersonated' },
  });
  check('request-supplied userId is rejected', response.status === 400, JSON.stringify(response));
  response = await call('PATCH', '/profile', {
    token: patient.token,
    body: { id: other.id },
  });
  check('id is not a mutable profile field', response.status === 400, JSON.stringify(response));
  response = await call('PATCH', '/profile', {
    token: patient.token,
    body: { role: 'platform_admin' },
  });
  check('role is not a mutable profile field', response.status === 400, JSON.stringify(response));
  response = await call('PATCH', '/profile', {
    token: patient.token,
    body: { password_hash: 'changed' },
  });
  check('password_hash is not a mutable profile field', response.status === 400, JSON.stringify(response));
  response = await call('PATCH', '/profile', {
    token: patient.token,
    body: { email: 'changed@example.test' },
  });
  check('email changes are rejected until a verification flow exists', response.status === 400, JSON.stringify(response));

  const invalidInputs = [
    ['empty name', { name: '  ' }],
    ['overlong name', { name: 'x'.repeat(121) }],
    ['invalid phone characters', { phone: 'call-me' }],
    ['phone with too many digits', { phone: `+${'1'.repeat(16)}` }],
    ['invalid date format', { dateOfBirth: '23/04/1998' }],
    ['impossible calendar date', { dateOfBirth: '1998-02-30' }],
    ['date outside MySQL DATE range', { dateOfBirth: '0001-01-01' }],
    ['future date', { dateOfBirth: '2999-01-01' }],
    ['non-HTTPS avatar URL', { avatarUrl: 'http://images.example.test/patient.png' }],
    ['invalid avatar URL', { avatarUrl: 'not a URL' }],
    ['overlong avatar URL', { avatarUrl: `https://${'a'.repeat(2040)}.test` }],
    ['empty patch', {}],
    ['non-object patch', []],
  ];
  for (const [label, body] of invalidInputs) {
    response = await call('PATCH', '/profile', { token: patient.token, body });
    check(`${label} is rejected`, response.status === 400, JSON.stringify(response));
  }

  response = await call('PATCH', '/profile', {
    token: patient.token,
    body: { name: 'Should Not Save', phone: 'invalid' },
  });
  const unchanged = await call('GET', '/profile', { token: patient.token });
  check(
    'invalid field prevents the whole partial update',
    response.status === 400 && unchanged.data.name === 'Patient Updated',
    JSON.stringify({ response, unchanged: unchanged.data }),
  );

  response = await call('GET', '/profile', { token: other.token });
  check(
    'another account receives only its own profile',
    response.status === 200 && response.data.id === other.id && response.data.name === other.name,
    JSON.stringify(response),
  );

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
