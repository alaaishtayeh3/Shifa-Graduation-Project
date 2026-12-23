// Home health readings (blood sugar, blood pressure, weight, pulse): what a reading
// may contain and how it compares with the usual adult reference ranges.
//
// The ranges are the common adult cut-offs (American Diabetes Association for blood
// sugar, American Heart Association for blood pressure, a resting pulse of 60-100).
// They describe a single reading only: they are not a diagnosis, and the app says so.

const KINDS = ['glucose', 'blood_pressure', 'weight', 'heart_rate'];
const GLUCOSE_CONTEXTS = ['fasting', 'after_meal', 'random'];
const MAX_PER_USER = 2000;

// The values a home device can show. Anything outside is a typing mistake.
const LIMITS = {
  glucose: [20, 600], // mg/dL
  systolic: [60, 260], // mmHg
  diastolic: [30, 160],
  weight: [2, 350], // kg
  heart_rate: [25, 250], // beats per minute
};

function number(value) {
  const n = typeof value === 'string' ? Number(value.trim()) : value;
  return typeof n === 'number' && Number.isFinite(n) ? Math.round(n * 10) / 10 : null;
}

function within(value, [low, high]) {
  return value !== null && value >= low && value <= high;
}

const DATE_TIME = /^(\d{4}-\d{2}-\d{2})[T ](\d{2}):(\d{2})$/;

// { kind, value, value2?, context?, note?, measuredAt? } -> { error } or { values }.
// measuredAt is the local Palestine time "YYYY-MM-DDTHH:MM"; it defaults to now.
function validate(body, now) {
  const input = body && typeof body === 'object' && !Array.isArray(body) ? body : {};
  const kind = input.kind;
  if (!KINDS.includes(kind)) return { error: `kind must be one of: ${KINDS.join(', ')}` };

  const value = number(input.value);
  let value2 = null;
  let context = null;
  if (kind === 'blood_pressure') {
    value2 = number(input.value2);
    if (!within(value, LIMITS.systolic)) return { error: 'value (systolic) must be between 60 and 260' };
    if (!within(value2, LIMITS.diastolic)) return { error: 'value2 (diastolic) must be between 30 and 160' };
    if (value2 >= value) return { error: 'The diastolic number must be lower than the systolic one' };
  } else if (!within(value, LIMITS[kind])) {
    const [low, high] = LIMITS[kind];
    return { error: `value must be between ${low} and ${high}` };
  }
  if (kind === 'glucose') {
    context = input.context ?? 'random';
    if (!GLUCOSE_CONTEXTS.includes(context)) {
      return { error: `context must be one of: ${GLUCOSE_CONTEXTS.join(', ')}` };
    }
  }

  const note = typeof input.note === 'string' ? input.note.trim().slice(0, 200) || null : null;

  let measuredAt = `${now.date} ${now.time}`;
  if (input.measuredAt !== undefined && input.measuredAt !== null && input.measuredAt !== '') {
    const match = typeof input.measuredAt === 'string' ? DATE_TIME.exec(input.measuredAt.trim()) : null;
    if (!match || Number(match[2]) > 23 || Number(match[3]) > 59) {
      return { error: 'measuredAt must look like 2026-05-01T08:30' };
    }
    measuredAt = `${match[1]} ${match[2]}:${match[3]}`;
    if (measuredAt > `${now.date} ${now.time}`) return { error: 'measuredAt cannot be in the future' };
  }
  return { values: { kind, value, value2, context, note, measuredAt } };
}

// 'low' | 'normal' | 'raised' | 'high' | 'very_high', or null when there is no range
// (weight needs a height to mean anything).
function level(kind, value, value2, context) {
  switch (kind) {
    case 'glucose':
      if (value < 70) return 'low';
      if (context === 'fasting') {
        if (value < 100) return 'normal';
        if (value < 126) return 'raised';
        return value >= 250 ? 'very_high' : 'high';
      }
      if (value < 140) return 'normal';
      if (value < 200) return 'raised';
      return value >= 300 ? 'very_high' : 'high';
    case 'blood_pressure':
      if (value >= 180 || value2 >= 120) return 'very_high';
      if (value >= 140 || value2 >= 90) return 'high';
      if (value >= 130 || value2 >= 80) return 'raised';
      if (value < 90 || value2 < 60) return 'low';
      return value >= 120 ? 'raised' : 'normal';
    case 'heart_rate':
      if (value < 50) return 'low';
      if (value <= 100) return 'normal';
      return value > 130 ? 'very_high' : 'high';
    default:
      return null;
  }
}

module.exports = { KINDS, GLUCOSE_CONTEXTS, MAX_PER_USER, validate, level };
