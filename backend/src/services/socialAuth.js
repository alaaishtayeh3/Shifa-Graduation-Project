// Checks the proof a user brings from Google or Facebook and returns who they are.
// The app gets that proof from the provider's own sign-in button and sends it to this server.
const crypto = require('crypto');
const jwt = require('jsonwebtoken');

class SocialAuthError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

const TIMEOUT_MS = 8000;

function googleClientIds() {
  return (process.env.GOOGLE_CLIENT_IDS || '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
}

function facebookConfig() {
  const appId = (process.env.FACEBOOK_APP_ID || '').trim();
  const appSecret = (process.env.FACEBOOK_APP_SECRET || '').trim();
  return appId && appSecret ? { appId, appSecret } : null;
}

// What the app may show: which buttons work, and the public ids it needs to start each sign-in.
function providers() {
  const google = googleClientIds();
  const facebook = facebookConfig();
  return {
    google: { enabled: google.length > 0, clientId: google[0] || null },
    facebook: { enabled: !!facebook, appId: facebook ? facebook.appId : null },
  };
}

async function getJson(url) {
  let res;
  try {
    res = await fetch(url, { signal: AbortSignal.timeout(TIMEOUT_MS) });
  } catch (err) {
    throw new SocialAuthError(502, 'Could not reach the sign-in provider, please try again');
  }
  let body = null;
  try {
    body = await res.json();
  } catch (err) {
    // handled below
  }
  return { ok: res.ok, status: res.status, body, headers: res.headers };
}

// ---------- Google ----------

const GOOGLE_ISSUERS = ['https://accounts.google.com', 'accounts.google.com'];
let googleKeys = { keys: [], expires: 0 };

async function loadGoogleKeys() {
  const url = process.env.GOOGLE_CERTS_URL || 'https://www.googleapis.com/oauth2/v3/certs';
  const res = await getJson(url);
  if (!res.ok || !res.body || !Array.isArray(res.body.keys)) {
    throw new SocialAuthError(502, 'Could not load Google sign-in keys, please try again');
  }
  const maxAge = /max-age=(\d+)/.exec(res.headers.get('cache-control') || '');
  googleKeys = {
    keys: res.body.keys,
    expires: Date.now() + (maxAge ? Number(maxAge[1]) : 3600) * 1000,
  };
}

async function googleKey(kid) {
  if (Date.now() >= googleKeys.expires) await loadGoogleKeys();
  let jwk = googleKeys.keys.find((k) => k.kid === kid);
  if (!jwk) {
    // Google rotates its keys, so an unknown key id may just mean our copy is old.
    await loadGoogleKeys();
    jwk = googleKeys.keys.find((k) => k.kid === kid);
  }
  return jwk ? crypto.createPublicKey({ key: jwk, format: 'jwk' }) : null;
}

// idToken: the Google ID token (a JWT) the app received after the user chose their account.
async function verifyGoogleIdToken(idToken) {
  const clientIds = googleClientIds();
  if (!clientIds.length) throw new SocialAuthError(501, 'Google sign-in is not set up on this server');

  const decoded = typeof idToken === 'string' ? jwt.decode(idToken, { complete: true }) : null;
  if (!decoded || !decoded.header.kid) throw new SocialAuthError(401, 'Invalid Google token');

  const key = await googleKey(decoded.header.kid);
  if (!key) throw new SocialAuthError(401, 'Invalid Google token');

  let payload;
  try {
    payload = jwt.verify(idToken, key, {
      algorithms: ['RS256'],
      audience: clientIds,
      issuer: GOOGLE_ISSUERS,
    });
  } catch (err) {
    throw new SocialAuthError(401, 'Invalid or expired Google token');
  }
  if (!payload.sub || !payload.email) {
    throw new SocialAuthError(400, 'The Google account did not share an email address');
  }
  if (payload.email_verified !== true && payload.email_verified !== 'true') {
    throw new SocialAuthError(401, 'The email address of this Google account is not verified');
  }
  return {
    providerUserId: String(payload.sub),
    email: String(payload.email).toLowerCase(),
    name: payload.name || String(payload.email).split('@')[0],
  };
}

// ---------- Facebook ----------

// accessToken: the user access token the app received from Facebook Login.
async function verifyFacebookToken(accessToken) {
  const config = facebookConfig();
  if (!config) throw new SocialAuthError(501, 'Facebook sign-in is not set up on this server');
  if (typeof accessToken !== 'string' || !accessToken) {
    throw new SocialAuthError(401, 'Invalid Facebook token');
  }

  const graph = process.env.FACEBOOK_GRAPH_URL || 'https://graph.facebook.com/v19.0';

  // Without this check a token that Facebook issued to some other app would be accepted.
  const debug = await getJson(
    `${graph}/debug_token?${new URLSearchParams({
      input_token: accessToken,
      access_token: `${config.appId}|${config.appSecret}`,
    })}`,
  );
  const info = debug.body && debug.body.data;
  if (!debug.ok || !info || info.is_valid !== true || String(info.app_id) !== config.appId) {
    throw new SocialAuthError(401, 'Invalid or expired Facebook token');
  }

  const me = await getJson(
    `${graph}/me?${new URLSearchParams({ fields: 'id,name,email', access_token: accessToken })}`,
  );
  if (!me.ok || !me.body || !me.body.id) throw new SocialAuthError(401, 'Invalid Facebook token');
  if (!me.body.email) {
    throw new SocialAuthError(
      400,
      'The Facebook account did not share an email address. Allow email access or use another sign-in method.',
    );
  }
  return {
    providerUserId: String(me.body.id),
    email: String(me.body.email).toLowerCase(),
    name: me.body.name || String(me.body.email).split('@')[0],
  };
}

module.exports = { SocialAuthError, providers, verifyGoogleIdToken, verifyFacebookToken };
