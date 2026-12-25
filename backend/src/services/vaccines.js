// The childhood vaccination schedule and the status of each dose for one child.
//
// The schedule lives in data/vaccine-schedule.json so it can be replaced with the official
// one without touching code. Dates are plain 'YYYY-MM-DD' strings in Palestine local time.
const schedule = require('../data/vaccine-schedule.json');
const { addDays, daysBetween } = require('./time');

// How many days before its due date a dose starts to show as "due".
const DUE_SOON_DAYS = 14;

function addMonths(date, months) {
  const [y, m, d] = date.split('-').map(Number);
  const target = new Date(Date.UTC(y, m - 1 + months, 1));
  const lastDay = new Date(
    Date.UTC(target.getUTCFullYear(), target.getUTCMonth() + 1, 0),
  ).getUTCDate();
  target.setUTCDate(Math.min(d, lastDay));
  return target.toISOString().slice(0, 10);
}

// done | overdue | due | upcoming
function doseStatus({ dueDate, givenOn, today }) {
  if (givenOn) return 'done';
  const graceEnd = addMonths(dueDate, schedule.graceMonths);
  if (today > graceEnd) return 'overdue';
  if (daysBetween(today, dueDate) <= DUE_SOON_DAYS) return 'due';
  return 'upcoming';
}

// `given` is a Map of dose code -> { givenOn, note }.
function buildDoses({ birthDate, given, today }) {
  return schedule.doses.map((dose) => {
    const dueDate = addMonths(birthDate, dose.dueMonths);
    const record = given.get(dose.code);
    return {
      code: dose.code,
      vaccine: dose.vaccine,
      dose: dose.dose,
      dueMonths: dose.dueMonths,
      dueDate,
      status: doseStatus({ dueDate, givenOn: record?.givenOn, today }),
      givenOn: record?.givenOn ?? null,
      note: record?.note ?? null,
    };
  });
}

// A short summary for the list of children.
function summarize(doses) {
  const open = doses.filter((d) => d.status !== 'done');
  const next = open.find((d) => d.status !== 'upcoming') || open[0] || null;
  return {
    total: doses.length,
    done: doses.length - open.length,
    overdue: doses.filter((d) => d.status === 'overdue').length,
    next: next && {
      code: next.code,
      vaccine: next.vaccine,
      dose: next.dose,
      dueDate: next.dueDate,
      status: next.status,
    },
  };
}

const isKnownDose = (code) => schedule.doses.some((d) => d.code === code);

module.exports = {
  source: schedule.source,
  addMonths,
  addDays,
  buildDoses,
  summarize,
  isKnownDose,
};
