// Runs the end-to-end suites in this folder against a temporary copy of the API.
//
//   npm test                    run every suite
//   npm test -- orders reports  run only suites whose file name contains one of these words
//   npm test -- --verbose       also print every passing check
//
// The temporary server listens on port 3300 with relaxed login limits (the suites create
// many accounts from one machine). It uses the database from .env: everything the suites
// create is deleted again, but do not point this at a database with real users.
const { spawn } = require('child_process');
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
require('dotenv').config({ path: path.join(ROOT, '.env') });

const PORT = 3300;
const API = `http://127.0.0.1:${PORT}/api`;

const args = process.argv.slice(2);
const verbose = args.includes('--verbose');
const filters = args.filter((a) => !a.startsWith('--'));
const suites = fs
  .readdirSync(__dirname)
  .filter((f) => f.endsWith('.e2e.js') && (!filters.length || filters.some((w) => f.includes(w))))
  .sort();

if (!suites.length) {
  console.error('No test suite matches', filters.join(', '));
  process.exit(1);
}

async function waitForApi() {
  for (let i = 0; i < 60; i++) {
    try {
      if ((await fetch(`${API}/health`)).ok) return;
    } catch (err) {
      // not up yet
    }
    await new Promise((r) => setTimeout(r, 250));
  }
  throw new Error('The test server did not start. Is MySQL running and is backend/.env filled in?');
}

function run(file) {
  return new Promise((resolve) => {
    const child = spawn(process.execPath, [path.join(__dirname, file)], {
      cwd: ROOT,
      env: { ...process.env, TEST_API_URL: API },
    });
    let output = '';
    child.stdout.on('data', (d) => (output += d));
    child.stderr.on('data', (d) => (output += d));
    child.on('exit', (code) => resolve({ code, output }));
  });
}

(async () => {
  const server = spawn(process.execPath, ['src/server.js'], {
    cwd: ROOT,
    env: {
      ...process.env,
      PORT: String(PORT),
      // Never call the real model from tests; a small daily limit lets the suite check it.
      AI_PROVIDER: 'demo',
      // Never call the real checkpoint service from tests.
      AWEENRAYEH_API_KEY: '',
      // Never ask the real Palestine Data service from tests: this address refuses at once.
      PALESTINE_DATA_BASE_URL: 'http://127.0.0.1:9',
      AI_DAILY_LIMIT: '6',
      AUTH_RATE_LIMIT_MAX: '100000',
      AUTH_EMAIL_RATE_LIMIT_MAX: '100000',
      // Fake Google/Facebook, served by tests/social-auth.e2e.js on port 3301.
      GOOGLE_CLIENT_IDS: 'test-google-client.apps.test',
      GOOGLE_CERTS_URL: 'http://127.0.0.1:3301/certs',
      FACEBOOK_APP_ID: 'test-fb-app',
      FACEBOOK_APP_SECRET: 'test-fb-secret',
      FACEBOOK_GRAPH_URL: 'http://127.0.0.1:3301/graph',
    },
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  let serverLog = '';
  server.stdout.on('data', (d) => (serverLog += d));
  server.stderr.on('data', (d) => (serverLog += d));

  let failed = 0;
  try {
    await waitForApi();
    console.log(`Running ${suites.length} suite(s) against a temporary server on port ${PORT}\n`);
    for (const file of suites) {
      const { code, output } = await run(file);
      const lines = output.split(/\r?\n/);
      const summary = lines.find((l) => /^(all \d+ checks passed|\d+ of \d+ FAILED)/.test(l)) || '(no summary: the suite crashed)';
      const ok = code === 0;
      if (!ok) failed++;
      console.log(`${ok ? 'PASS' : 'FAIL'}  ${file.padEnd(28)} ${summary}`);
      const shown = verbose ? lines : lines.filter((l) => !l.startsWith('PASS') && !/^(all \d+ checks passed)/.test(l));
      if (verbose || !ok) {
        const text = shown.join('\n').trim();
        if (text) console.log(text.split('\n').map((l) => `      ${l}`).join('\n'));
      }
    }
  } catch (err) {
    failed++;
    console.error(err.message);
    if (serverLog.trim()) console.error(serverLog.trim());
  } finally {
    server.kill();
  }

  console.log(failed ? `\n${failed} suite(s) failed` : '\nAll suites passed');
  process.exit(failed ? 1 : 0);
})();
