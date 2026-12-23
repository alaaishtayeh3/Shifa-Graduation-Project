// The monthly health report: one month of a patient's readings, medicine doses,
// children's vaccines and home medicine box, put together to show a doctor.
//
// Everything here is plain arithmetic on the patient's own records. The optional
// written summary (routes/healthReport.js) hands these numbers, and nothing that
// names the patient, to the assistant model; without a model it uses summaryText().

const { addDays, daysBetween } = require('./time');
const readings = require('./healthReadings');

const MONTH = /^(\d{4})-(\d{2})$/;
const MAX_MONTHS_BACK = 24;

function monthEnd(month) {
  const [year, m] = month.split('-').map(Number);
  const last = new Date(Date.UTC(year, m, 0)).getUTCDate();
  return `${month}-${String(last).padStart(2, '0')}`;
}

// 'YYYY-MM' (default: this month) -> { month, from, to, end, complete } or { error }.
// `to` stops at today for the month in progress.
function monthRange(month, today) {
  const current = today.slice(0, 7);
  const value = month === undefined || month === null || month === '' ? current : String(month);
  const match = MONTH.exec(value);
  if (!match || Number(match[2]) < 1 || Number(match[2]) > 12) return { error: 'month must look like 2026-05' };
  if (value > current) return { error: 'month cannot be in the future' };
  const [cy, cm] = current.split('-').map(Number);
  const back = (cy - Number(match[1])) * 12 + (cm - Number(match[2]));
  if (back > MAX_MONTHS_BACK) return { error: `Reports go back ${MAX_MONTHS_BACK} months` };
  const from = `${value}-01`;
  const end = monthEnd(value);
  return { month: value, from, end, to: end < today ? end : today, complete: end < today };
}

const round1 = (n) => Math.round(n * 10) / 10;
const avg = (list) => (list.length ? round1(list.reduce((s, n) => s + n, 0) / list.length) : null);

// rows: { kind, value, value2, context, measuredAt } of one month, any order.
function summariseReadings(rows) {
  const sorted = [...rows].sort((a, b) => (a.measuredAt < b.measuredAt ? -1 : 1));
  const out = {};
  for (const kind of readings.KINDS) {
    const list = sorted.filter((r) => r.kind === kind);
    if (!list.length) continue;
    const values = list.map((r) => Number(r.value));
    const levels = list.map((r) => readings.level(kind, Number(r.value), r.value2 === null ? null : Number(r.value2), r.context));
    const entry = {
      count: list.length,
      average: avg(values),
      min: Math.min(...values),
      max: Math.max(...values),
      outOfRange: kind === 'weight' ? null : levels.filter((l) => l && l !== 'normal').length,
      veryHigh: levels.filter((l) => l === 'very_high').length,
      low: levels.filter((l) => l === 'low').length,
      first: { value: values[0], measuredAt: list[0].measuredAt },
      last: { value: values[values.length - 1], measuredAt: list[list.length - 1].measuredAt },
    };
    if (kind === 'blood_pressure') {
      const lower = list.map((r) => Number(r.value2));
      entry.average2 = avg(lower);
      entry.max2 = Math.max(...lower);
      entry.first.value2 = lower[0];
      entry.last.value2 = lower[lower.length - 1];
    }
    if (kind === 'glucose') {
      entry.byContext = {};
      for (const context of readings.GLUCOSE_CONTEXTS) {
        const of = list.filter((r) => r.context === context).map((r) => Number(r.value));
        if (of.length) entry.byContext[context] = { count: of.length, average: avg(of) };
      }
    }
    if (kind === 'weight') entry.change = round1(entry.last.value - entry.first.value);
    out[kind] = entry;
  }
  return out;
}

// How many doses were due in [from, to] and what was recorded for them.
// schedules: { id, name, startDate, endDate, active, times: ['08:00', ...] }
// logs: { scheduleId, date, status } inside the range.
// A schedule that is switched off counts only the doses that were recorded.
function adherence(schedules, logs, from, to) {
  const items = [];
  for (const s of schedules) {
    const own = logs.filter((l) => l.scheduleId === s.id);
    const taken = own.filter((l) => l.status === 'taken').length;
    const skipped = own.filter((l) => l.status === 'skipped').length;
    let expected = taken + skipped;
    if (s.active && s.times.length) {
      const start = s.startDate > from ? s.startDate : from;
      const stop = s.endDate && s.endDate < to ? s.endDate : to;
      const days = stop >= start ? daysBetween(start, stop) + 1 : 0;
      expected = Math.max(expected, days * s.times.length);
    }
    if (!expected) continue;
    items.push({
      name: s.name,
      expected,
      taken,
      skipped,
      missed: expected - taken - skipped,
      rate: Math.round((taken / expected) * 100),
    });
  }
  const sum = (key) => items.reduce((n, i) => n + i[key], 0);
  const expected = sum('expected');
  return {
    expected,
    taken: sum('taken'),
    skipped: sum('skipped'),
    missed: sum('missed'),
    rate: expected ? Math.round((sum('taken') / expected) * 100) : null,
    items: items.sort((a, b) => a.rate - b.rate),
  };
}

// What deserves the doctor's eye, most important first. Codes; the app words them.
function highlights(report) {
  const out = [];
  const r = report.readings;
  if (r.blood_pressure?.veryHigh) out.push({ level: 'warning', code: 'bp_very_high', count: r.blood_pressure.veryHigh });
  if (r.glucose?.low) out.push({ level: 'warning', code: 'glucose_low', count: r.glucose.low });
  if (r.glucose?.veryHigh) out.push({ level: 'warning', code: 'glucose_very_high', count: r.glucose.veryHigh });
  for (const kind of ['blood_pressure', 'glucose', 'heart_rate']) {
    const k = r[kind];
    if (k && k.outOfRange && k.outOfRange * 2 >= k.count) {
      out.push({ level: 'attention', code: 'mostly_out_of_range', kind, count: k.outOfRange, of: k.count });
    }
  }
  const m = report.medicines;
  if (m.rate !== null && m.rate < 80) out.push({ level: 'attention', code: 'low_adherence', rate: m.rate });
  if (r.weight && Math.abs(r.weight.change) >= 2) out.push({ level: 'info', code: 'weight_change', change: r.weight.change });
  if (report.vaccinations.overdue) out.push({ level: 'attention', code: 'vaccines_overdue', count: report.vaccinations.overdue });
  if (report.homeBox.expired) out.push({ level: 'info', code: 'expired_at_home', count: report.homeBox.expired });
  if (m.rate !== null && m.rate >= 90) out.push({ level: 'good', code: 'good_adherence', rate: m.rate });
  for (const kind of ['blood_pressure', 'glucose']) {
    const k = r[kind];
    if (k && k.count >= 3 && k.outOfRange === 0) out.push({ level: 'good', code: 'in_range', kind });
  }
  const recorded = Object.values(r).reduce((n, k) => n + k.count, 0);
  if (!recorded && m.expected === 0) out.push({ level: 'info', code: 'nothing_recorded' });
  return out;
}

const KIND_NAMES = {
  ar: { glucose: 'السكر', blood_pressure: 'الضغط', weight: 'الوزن', heart_rate: 'النبض' },
  en: { glucose: 'blood sugar', blood_pressure: 'blood pressure', weight: 'weight', heart_rate: 'pulse' },
};

function readingLine(kind, k, lang) {
  const name = KIND_NAMES[lang][kind];
  if (kind === 'blood_pressure') {
    return lang === 'ar'
      ? `- ${name}: ${k.count} قراءة، المتوسط ${k.average}/${k.average2}، ${k.outOfRange} منها فوق الطبيعي.`
      : `- ${name}: ${k.count} readings, average ${k.average}/${k.average2}, ${k.outOfRange} above the usual range.`;
  }
  if (kind === 'weight') {
    const change = k.change > 0 ? `+${k.change}` : `${k.change}`;
    return lang === 'ar'
      ? `- ${name}: من ${k.first.value} إلى ${k.last.value} كغ (${change}).`
      : `- ${name}: from ${k.first.value} to ${k.last.value} kg (${change}).`;
  }
  return lang === 'ar'
    ? `- ${name}: ${k.count} قراءة، المتوسط ${k.average}، ${k.outOfRange} منها خارج الطبيعي.`
    : `- ${name}: ${k.count} readings, average ${k.average}, ${k.outOfRange} outside the usual range.`;
}

// A plain summary written from the numbers, for when no model is set up or it fails.
function summaryText(report, language) {
  const lang = language === 'en' ? 'en' : 'ar';
  const lines = [];
  const kinds = readings.KINDS.filter((k) => report.readings[k]);
  if (kinds.length) {
    lines.push(lang === 'ar' ? 'قراءاتك هذا الشهر:' : 'Your readings this month:');
    for (const kind of kinds) lines.push(readingLine(kind, report.readings[kind], lang));
  }
  const m = report.medicines;
  if (m.rate !== null) {
    lines.push(lang === 'ar'
      ? `- الأدوية: أخذت ${m.taken} من ${m.expected} جرعة (${m.rate}٪).`
      : `- Medicines: you took ${m.taken} of ${m.expected} doses (${m.rate}%).`);
  }
  if (report.vaccinations.overdue) {
    lines.push(lang === 'ar'
      ? `- تطعيمات متأخرة للأطفال: ${report.vaccinations.overdue}.`
      : `- Overdue child vaccines: ${report.vaccinations.overdue}.`);
  }
  if (!lines.length) {
    return lang === 'ar'
      ? 'لا توجد قراءات أو جرعات مسجلة في هذا الشهر. سجّل قياساتك وجرعاتك ليظهر تقريرك هنا.'
      : 'Nothing was recorded this month. Record your readings and doses to see your report here.';
  }
  lines.push(lang === 'ar'
    ? 'اعرض هذا التقرير على طبيبك أو الصيدلي؛ فهو يجمع ما سجلته فقط ولا يُعد تشخيصًا.'
    : 'Show this report to your doctor or pharmacist: it only gathers what you recorded and is not a diagnosis.');
  return lines.join('\n');
}

// The instructions and facts the model gets. No name, email or free-text notes:
// only numbers and medicine names the patient typed for their own reminders.
function modelBrief(report, language) {
  const facts = {
    month: report.month,
    monthComplete: report.complete,
    readings: report.readings,
    medicines: { ...report.medicines, items: report.medicines.items.map(({ name, expected, taken, rate }) => ({ name, expected, taken, rate })) },
    childVaccinesOverdue: report.vaccinations.overdue,
    expiredMedicinesAtHome: report.homeBox.expired,
    highlights: report.highlights.map((h) => h.code),
  };
  return [
    'Task for this conversation: write the patient\'s monthly health summary from the facts below.',
    'Units: blood sugar mg/dL, blood pressure mmHg (value/value2 = systolic/diastolic), weight kg, pulse beats per minute.',
    'Usual adult ranges: fasting sugar 70-99, two hours after a meal under 140; blood pressure under 120/80; resting pulse 60-100.',
    'Write 4 to 7 short lines starting with "-": what went well, what to watch, and questions worth asking the doctor at the next visit.',
    'Do not greet; start with the first line. Write numbers as digits (for example 128/82 or 85%), never in words.',
    'Talk to the patient as "you". Use only these facts; never invent numbers. No diagnosis, no medicine doses, never suggest changing a prescription.',
    'If a reading was very high or very low, say to repeat it and contact a doctor, and to call 101 if it comes with severe symptoms.',
    `End with one line saying it is not a diagnosis. Answer in ${language === 'en' ? 'English' : 'Arabic'}.`,
    '',
    `Facts (JSON): ${JSON.stringify(facts)}`,
  ].join('\n');
}

module.exports = { monthRange, monthEnd, summariseReadings, adherence, highlights, summaryText, modelBrief, addDays };
