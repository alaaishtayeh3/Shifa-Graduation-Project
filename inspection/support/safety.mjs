import fs from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';

export const evidenceDir = process.env.SHIFA_EVIDENCE_DIR ??
  path.join(os.tmpdir(), 'shifa-patient-inspection');

const evidenceFile = path.join(evidenceDir, 'evidence.ndjson');
const secretPatterns = [
  /\bBearer\s+[^\s"']+/gi,
  /\b[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\b/g,
  /[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/gi,
  /([?&](?:token|access_token|code|email|password)=)[^&\s]*/gi,
];

export function sanitizedPath(rawUrl) {
  try {
    const url = new URL(rawUrl);
    const route = url.pathname.replace(/\b\d+\b/g, '[id]').replace(/[0-9a-f]{8}-[0-9a-f-]{27,}/gi, '[id]');
    return `${url.origin}${route}`;
  } catch {
    return '[invalid-url]';
  }
}

export function sanitizeText(value) {
  return secretPatterns.reduce((text, pattern) => text.replace(pattern, '[redacted]'), String(value));
}

export async function recordEvidence(record) {
  await fs.mkdir(evidenceDir, { recursive: true });
  await fs.appendFile(evidenceFile, `${JSON.stringify({ at: new Date().toISOString(), ...record })}\n`, 'utf8');
}

function localOrigin(url) {
  return ['127.0.0.1', 'localhost', '::1'].includes(url.hostname);
}

export async function installReadOnlyGuards(page, testInfo, { allowSingleLoginPost = false } = {}) {
  const blocked = [];
  const blockedByCategory = {
    mutation: [],
    unreviewedGet: [],
    unreviewedHead: [],
    externalOrigin: [],
    invalidUrl: [],
  };
  let loginPostUsed = false;
  const base = new URL(testInfo.project.use.baseURL ?? process.env.SHIFA_BASE_URL ?? 'http://127.0.0.1:8081');
  const api = new URL(process.env.SHIFA_API_ORIGIN ?? 'http://127.0.0.1:3000');
  const permittedOrigins = new Set([base.origin, api.origin]);
  const reviewedReadOnlyApiPaths = [
    /^\/api\/medicines\/?$/,
    /^\/api\/medicines\/\d+\/offers\/?$/,
    /^\/api\/pharmacies\/?$/,
    /^\/api\/pharmacies\/\d+(?:\/(?:medicines|ratings))?\/?$/,
    /^\/api\/auth\/providers\/?$/,
    /^\/api\/auth\/me\/?$/,
  ];

  page.on('console', async (message) => {
    if (message.type() === 'error' || message.type() === 'warning') {
      const location = message.location();
      await recordEvidence({ kind: 'console', level: message.type(), url: sanitizedPath(location.url), line: location.lineNumber });
    }
  });
  page.on('pageerror', async (error) => {
    // Error messages can contain response text or user data. Record occurrence only.
    await recordEvidence({ kind: 'pageerror', name: sanitizeText(error.name) });
  });
  page.on('requestfailed', async (request) => {
    await recordEvidence({ kind: 'requestfailed', method: request.method(), url: sanitizedPath(request.url()), failure: 'request-failed' });
  });
  page.on('response', async (response) => {
    if (response.status() >= 400) {
      await recordEvidence({ kind: 'http-error', method: response.request().method(), status: response.status(), url: sanitizedPath(response.url()) });
    }
  });

  await page.route('**/*', async (route) => {
    const request = route.request();
    const method = request.method().toUpperCase();
    let url;
    try { url = new URL(request.url()); } catch {
      const item = { method, url: '[invalid-url]', category: 'invalidUrl' };
      blocked.push(item);
      blockedByCategory.invalidUrl.push(item);
      await recordEvidence({ kind: 'blocked-request', method, url: '[invalid-url]' });
      return route.abort();
    }

    // Permit only local app/API origins. This denies external navigations, uploads, and
    // browser-side calls to third-party services by default.
    if (!localOrigin(url) || !permittedOrigins.has(url.origin)) {
      const item = { method, url: sanitizedPath(url.href), category: 'externalOrigin' };
      blocked.push(item);
      blockedByCategory.externalOrigin.push(item);
      await recordEvidence({ kind: 'blocked-origin', method, url: sanitizedPath(url.href) });
      return route.abort();
    }

    // One explicitly opted-in login request is the only permitted mutation. Never record
    // its body, headers, response body, or credentials.
    if (method === 'POST' && url.origin === api.origin &&
        url.pathname === '/api/auth/login' && url.search === '' &&
        allowSingleLoginPost && !loginPostUsed) {
      let body;
      try { body = request.postDataJSON(); } catch { body = null; }
      const keys = body && typeof body === 'object' && !Array.isArray(body)
        ? Object.keys(body).sort().join(',')
        : '';
      const contentType = request.headers()['content-type']?.split(';')[0]?.trim().toLowerCase();
      if (contentType === 'application/json' && keys === 'email,password' &&
          typeof body.email === 'string' && body.email.length > 0 &&
          typeof body.password === 'string' && body.password.length > 0) {
        loginPostUsed = true;
        await recordEvidence({ kind: 'approved-test-login-post', url: sanitizedPath(url.href), count: 1 });
        return route.continue();
      }
    }

    if (!['GET', 'HEAD', 'OPTIONS'].includes(method)) {
      const item = { method, url: sanitizedPath(url.href), category: 'mutation' };
      blocked.push(item);
      blockedByCategory.mutation.push(item);
      await recordEvidence({ kind: 'blocked-mutation', method, url: item.url });
      return route.abort('blockedbyclient');
    }

    // Only browse public catalog reads whose route declarations were found in the backend.
    // Authenticated/personal endpoints and unreviewed GET routes fail closed as well.
    if (url.origin === api.origin && ['GET', 'HEAD'].includes(method) &&
        !reviewedReadOnlyApiPaths.some((pattern) => pattern.test(url.pathname))) {
      const category = method === 'HEAD' ? 'unreviewedHead' : 'unreviewedGet';
      const item = { method, url: sanitizedPath(url.href), category };
      blocked.push(item);
      blockedByCategory[category].push(item);
      await recordEvidence({ kind: `blocked-${category}`, method, url: item.url });
      return route.abort('blockedbyclient');
    }

    return route.continue();
  });

  return { blocked, blockedByCategory };
}

export async function saveScreenshot(page, testInfo, label) {
  const dir = path.join(evidenceDir, 'screenshots');
  await fs.mkdir(dir, { recursive: true });
  const filename = `${testInfo.project.name}-${testInfo.title.replace(/[^a-z0-9]+/gi, '-').toLowerCase()}-${label}.png`;
  const target = path.join(dir, filename);
  await page.screenshot({ path: target, fullPage: true, animations: 'disabled' });
  await recordEvidence({ kind: 'screenshot', file: target, project: testInfo.project.name, label });
  return target;
}
