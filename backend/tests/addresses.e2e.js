// Patient address book CRUD, ownership isolation, validation and default transitions.
// Run with `npm run test:profile`, which always uses its throwaway MySQL database.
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
    // A 204 delete response has no body.
  }
  return { status: response.status, data };
}

async function register(label) {
  const email = `${label}${tag}@test.local`;
  const response = await call('POST', '/auth/register', {
    body: { name: label, email, password: 'password123' },
  });
  if (response.status !== 201) {
    throw new Error(`Could not create address test account: ${JSON.stringify(response)}`);
  }
  users.push(email);
  return { ...response.data.user, token: response.data.token };
}

function address(overrides = {}) {
  return {
    label: 'home',
    city: 'Ramallah',
    area: 'Al-Bireh',
    neighborhood: 'Central',
    street: 'Main Street',
    ...overrides,
  };
}

(async () => {
  for (const [method, route, body] of [
    ['GET', '/profile/addresses'],
    ['POST', '/profile/addresses', address()],
    ['PATCH', '/profile/addresses/1', { city: 'Unauthenticated' }],
    ['DELETE', '/profile/addresses/1'],
  ]) {
    const response = await call(method, route, { body });
    check(`unauthenticated ${method} ${route} is rejected`, response.status === 401, JSON.stringify(response));
  }

  const owner = await register('addresses-owner-');
  const other = await register('addresses-other-');

  let response = await call('GET', '/profile/addresses?userId=' + other.id, { token: owner.token });
  check('address list is scoped to the authenticated user', response.status === 200 && Array.isArray(response.data) && response.data.length === 0, JSON.stringify(response));

  response = await call('POST', '/profile/addresses', {
    token: owner.token,
    body: address({
      isDefault: true,
      buildingDetails: 'Building 12, floor 3, apartment 4',
      deliveryInstructions: 'Call on arrival',
      latitude: 31.9038,
      longitude: 35.2034,
    }),
  });
  const first = response.data;
  check(
    'create address returns the saved address as default',
    response.status === 201 &&
      first.label === 'home' &&
      first.city === 'Ramallah' &&
      first.buildingDetails === 'Building 12, floor 3, apartment 4' &&
      first.deliveryInstructions === 'Call on arrival' &&
      first.latitude === 31.9038 &&
      first.longitude === 35.2034 &&
      first.isDefault === true,
    JSON.stringify(response),
  );

  response = await call('POST', '/profile/addresses', {
    token: owner.token,
    body: address({ label: 'work', city: 'Jerusalem', isDefault: false }),
  });
  const second = response.data;
  check('same user can add multiple addresses', response.status === 201 && second.id !== first.id && second.isDefault === false, JSON.stringify(response));

  response = await call('GET', '/profile/addresses', { token: owner.token });
  check('list returns both owned addresses', response.status === 200 && response.data.length === 2 && response.data.every((item) => item.id === first.id || item.id === second.id), JSON.stringify(response));

  response = await call('PATCH', `/profile/addresses/${second.id}`, {
    token: owner.token,
    body: {
      city: 'Nablus',
      buildingDetails: '',
      deliveryInstructions: null,
      latitude: 32.2211,
      longitude: 35.2544,
      isDefault: true,
    },
  });
  check(
    'patch edits fields, clears optional text, and changes default atomically',
    response.status === 200 &&
    response.data.city === 'Nablus' &&
      response.data.buildingDetails === null &&
      response.data.deliveryInstructions === null &&
      response.data.latitude === 32.2211 &&
      response.data.longitude === 35.2544 &&
      response.data.isDefault === true,
    JSON.stringify(response),
  );
  let list = await call('GET', '/profile/addresses', { token: owner.token });
  check(
    'changing default clears the previous default',
    list.status === 200 && list.data.filter((item) => item.isDefault).length === 1 && list.data.find((item) => item.id === first.id).isDefault === false,
    JSON.stringify(list),
  );

  const concurrent = await Promise.all([
    call('PATCH', `/profile/addresses/${first.id}`, { token: owner.token, body: { isDefault: true } }),
    call('PATCH', `/profile/addresses/${second.id}`, { token: owner.token, body: { isDefault: true } }),
  ]);
  list = await call('GET', '/profile/addresses', { token: owner.token });
  check(
    'concurrent default changes serialize with exactly one final default',
    concurrent.every((item) => item.status === 200) &&
      list.data.filter((item) => item.isDefault).length === 1,
    JSON.stringify({ concurrent, list: list.data }),
  );

  response = await call('PATCH', `/profile/addresses/${first.id}`, {
    token: other.token,
    body: { city: 'Unauthorized' },
  });
  check('another user cannot modify an address', response.status === 404, JSON.stringify(response));
  response = await call('DELETE', `/profile/addresses/${first.id}`, { token: other.token });
  check('another user cannot delete an address', response.status === 404, JSON.stringify(response));
  const otherList = await call('GET', '/profile/addresses', { token: other.token });
  check('foreign address ids do not reveal another user address', otherList.status === 200 && otherList.data.length === 0, JSON.stringify(otherList));

  const invalidInputs = [
    ['unknown category', { label: 'school' }],
    ['empty required city', { city: '  ' }],
    ['overlong area', { area: 'x'.repeat(121) }],
    ['unknown userId field', { userId: other.id }],
    ['out-of-range latitude', { latitude: 91, longitude: 30 }],
    ['out-of-range longitude', { latitude: 30, longitude: 181 }],
    ['latitude without longitude', { latitude: 30 }],
    ['non-numeric coordinates', { latitude: '30', longitude: '35' }],
    ['non-boolean default flag', { isDefault: 'true' }],
  ];
  for (const [label, body] of invalidInputs) {
    response = await call('POST', '/profile/addresses', {
      token: owner.token,
      body: address(body),
    });
    check(`${label} is rejected`, response.status === 400, JSON.stringify(response));
  }

  response = await call('PATCH', `/profile/addresses/${first.id}`, {
    token: owner.token,
    body: {},
  });
  check('empty address patch is rejected', response.status === 400, JSON.stringify(response));

  response = await call('PATCH', `/profile/addresses/${second.id}`, {
    token: owner.token,
    body: { latitude: null },
  });
  check('coordinates cannot be cleared one at a time', response.status === 400, JSON.stringify(response));
  response = await call('PATCH', `/profile/addresses/${second.id}`, {
    token: owner.token,
    body: { latitude: null, longitude: null },
  });
  check('coordinate pair can be cleared together', response.status === 200 && response.data.latitude === null && response.data.longitude === null, JSON.stringify(response));
  response = await call('PATCH', `/profile/addresses/${second.id}`, {
    token: owner.token,
    body: { city: 'Should Not Save', latitude: 35 },
  });
  const unchanged = await call('GET', '/profile/addresses', { token: owner.token });
  check(
    'invalid coordinate pair prevents partial field changes',
    response.status === 400 && unchanged.data.find((item) => item.id === second.id).city === 'Nablus',
    JSON.stringify({ response, addresses: unchanged.data }),
  );
  response = await call('PATCH', '/profile/addresses/not-an-id', {
    token: owner.token,
    body: { city: 'Valid City' },
  });
  check('malformed address id is rejected', response.status === 400, JSON.stringify(response));

  response = await call('GET', '/profile/addresses', { token: owner.token });
  const defaultId = response.data.find((item) => item.isDefault)?.id;
  const nonDefaultId = response.data.find((item) => !item.isDefault)?.id;
  const deletedDefault = await call('DELETE', `/profile/addresses/${defaultId}`, { token: owner.token });
  list = await call('GET', '/profile/addresses', { token: owner.token });
  check(
    'deleting the default leaves remaining addresses with no default',
    deletedDefault.status === 204 && list.status === 200 && list.data.length === 1 && !list.data[0].isDefault,
    JSON.stringify({ deletedDefault: deletedDefault.status, list: list.data }),
  );
  const deletedRemaining = await call('DELETE', `/profile/addresses/${nonDefaultId}`, { token: owner.token });
  list = await call('GET', '/profile/addresses', { token: owner.token });
  check('non-default address can be deleted and list becomes empty', deletedRemaining.status === 204 && list.status === 200 && list.data.length === 0, JSON.stringify({ deletedRemaining: deletedRemaining.status, list: list.data }));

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
