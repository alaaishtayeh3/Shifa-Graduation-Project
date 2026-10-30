// Looks up official drug labels in openFDA (https://open.fda.gov/apis/drug/label/).
// Nothing here generates medical text: every sentence returned comes from an FDA label.

const BASE_URL = process.env.OPENFDA_BASE_URL || 'https://api.fda.gov';
const TIMEOUT_MS = Number(process.env.OPENFDA_TIMEOUT_MS) || 8000;
const CACHE_TTL_MS = 24 * 60 * 60 * 1000;
const MISSING_TTL_MS = 60 * 60 * 1000;
const CACHE_MAX = 200;

// Names used in Palestine and Europe that the US label database spells differently.
const SYNONYMS = {
  paracetamol: 'acetaminophen',
  salbutamol: 'albuterol',
  adrenaline: 'epinephrine',
  noradrenaline: 'norepinephrine',
  'vitamin c': 'ascorbic acid',
  'vitamin d': 'cholecalciferol',
  'vitamin b12': 'cyanocobalamin',
  glibenclamide: 'glyburide',
  lignocaine: 'lidocaine',
  frusemide: 'furosemide',
  rifampicin: 'rifampin',
  'acetylsalicylic acid': 'aspirin',
  'amoxicillin clavulanate': 'amoxicillin and clavulanate potassium',
};

class OpenFdaError extends Error {
  constructor(kind, message) {
    super(message);
    this.kind = kind; // 'not_found' | 'unavailable'
  }
}

const cache = new Map(); // term -> { expires, value }

function remember(term, value, ttl) {
  if (cache.size >= CACHE_MAX) cache.delete(cache.keys().next().value);
  cache.set(term, { expires: Date.now() + ttl, value });
}

// The name to search for: lower case, no quotes, and the US spelling when we know it.
function searchTerm(name) {
  const clean = String(name).replace(/["\\]/g, ' ').replace(/\s+/g, ' ').trim().toLowerCase();
  return SYNONYMS[clean] || clean;
}

function sectionCount(label) {
  return Object.values(label).filter((v) => Array.isArray(v) && v.length).length;
}

// Several labels usually match (different manufacturers). Prefer an exact generic name,
// then the most complete label, then the newest.
function pickBest(results, term) {
  const exact = (r) => (r.openfda?.generic_name || []).some((n) => n.toLowerCase() === term);
  return [...results].sort(
    (a, b) =>
      Number(exact(b)) - Number(exact(a)) ||
      sectionCount(b) - sectionCount(a) ||
      String(b.effective_time || '').localeCompare(String(a.effective_time || '')),
  )[0];
}

// The best FDA label for a medicine name. Throws OpenFdaError when there is none or when
// openFDA cannot be reached. Results (and "not found") are cached.
async function fetchLabel(name) {
  const term = searchTerm(name);
  if (!term) throw new OpenFdaError('not_found', 'A medicine name is required');

  const hit = cache.get(term);
  if (hit && hit.expires > Date.now()) {
    if (!hit.value) throw new OpenFdaError('not_found', `No FDA label found for "${term}"`);
    return hit.value;
  }

  const url = new URL('/drug/label.json', BASE_URL);
  url.searchParams.set(
    'search',
    `openfda.generic_name:"${term}" OR openfda.brand_name:"${term}" OR openfda.substance_name:"${term}"`,
  );
  url.searchParams.set('limit', '10');
  if (process.env.OPENFDA_API_KEY) url.searchParams.set('api_key', process.env.OPENFDA_API_KEY);

  let response;
  try {
    response = await fetch(url, { signal: AbortSignal.timeout(TIMEOUT_MS) });
  } catch (err) {
    throw new OpenFdaError('unavailable', 'The FDA drug information service did not respond');
  }

  if (response.status === 404) {
    remember(term, null, MISSING_TTL_MS);
    throw new OpenFdaError('not_found', `No FDA label found for "${term}"`);
  }
  if (!response.ok) {
    throw new OpenFdaError('unavailable', `The FDA drug information service returned ${response.status}`);
  }

  let body;
  try {
    body = await response.json();
  } catch (err) {
    throw new OpenFdaError('unavailable', 'The FDA drug information service sent an unreadable answer');
  }
  if (!Array.isArray(body.results) || !body.results.length) {
    remember(term, null, MISSING_TTL_MS);
    throw new OpenFdaError('not_found', `No FDA label found for "${term}"`);
  }

  const label = pickBest(body.results, term);
  const value = { term, label, retrievedAt: new Date().toISOString() };
  remember(term, value, CACHE_TTL_MS);
  return value;
}

function clearCache() {
  cache.clear();
}

module.exports = { fetchLabel, searchTerm, clearCache, OpenFdaError, BASE_URL };
