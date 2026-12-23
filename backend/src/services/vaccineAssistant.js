// The vaccine assistant: the health assistant, told about one child's vaccination schedule.
//
// The model gets the child's age, sex (if given) and every dose with its status and dates,
// so it can answer "what is next?" or "we missed a dose". It never gets the child's name.
// The schedule is the reference one in data/vaccine-schedule.json; when it is not the official
// Palestinian one, the model is told to say so and to send parents to their health centre.

// Whole months from birth to today (both 'YYYY-MM-DD').
function ageInMonths(birthDate, today) {
  const [by, bm, bd] = birthDate.split('-').map(Number);
  const [ty, tm, td] = today.split('-').map(Number);
  let months = (ty - by) * 12 + (tm - bm);
  if (td < bd) months -= 1;
  return Math.max(0, months);
}

function ageText(months) {
  if (months < 1) return 'under 1 month old';
  if (months < 24) return `${months} month${months === 1 ? '' : 's'} old`;
  const years = Math.floor(months / 12);
  const rest = months % 12;
  return `${years} years${rest ? ` and ${rest} month${rest === 1 ? '' : 's'}` : ''} old`;
}

const STATUS = {
  done: 'given',
  overdue: 'OVERDUE (past its due date and grace period, not recorded as given)',
  due: 'due now or within two weeks',
  upcoming: 'upcoming',
};

// The text added to the assistant's instructions for this child.
function buildContext({ child, doses, today, source }) {
  const months = ageInMonths(child.birthDate, today);
  const sex = child.sex === 'male' ? 'boy' : child.sex === 'female' ? 'girl' : 'child (sex not given)';
  const lines = doses.map((d) => {
    const parts = [`- ${d.vaccine.en}, ${d.dose.en}: due ${d.dueDate} (at ${d.dueMonths} months), ${STATUS[d.status] || d.status}`];
    if (d.givenOn) parts.push(`given on ${d.givenOn}`);
    return parts.join(', ');
  });
  const official = source && source.official;
  return [
    'In this conversation you are the Shifa vaccine assistant. You are talking with a parent about one child\'s routine vaccinations.',
    '',
    'Extra rules for this conversation:',
    '- Answer questions about this child\'s vaccines: what is next and when, what each vaccine protects against, what to expect after a vaccine, missed or late doses, and getting a vaccine while mildly ill.',
    '- Use the schedule below for dates and statuses. Do not invent vaccines or dates that are not in it.',
    official
      ? '- This is the official schedule; still, the health centre has the final say for this child.'
      : '- This schedule is an approximate reference based on WHO guidance, NOT the official Palestinian Ministry of Health schedule. When you talk about dates, say briefly that the parent should confirm them with the paediatrician or the maternal and child health centre (مركز الأمومة والطفولة).',
    '- Never say a vaccine can be skipped, and never discourage vaccination. For missed or overdue doses, say a catch-up is usually possible and the health centre decides how.',
    '- Common mild reactions are pain, redness or swelling where the needle went, mild fever and fussiness for a day or two. Never give a dose of any fever or pain medicine; say the pharmacist or doctor decides it.',
    '- Warning signs that need a doctor the same day: fever of 40°C or more, fever lasting more than two days, crying that does not stop for three hours or more, a very sleepy or floppy child, or redness that keeps spreading. Trouble breathing, swelling of the face or throat, blue lips or a seizure need an ambulance on 101 at once.',
    '- Do not assume whether you are talking with the mother or the father: in Arabic address the parent in a neutral way (for example with plural forms such as "لا تقلقوا").',
    '- If asked about other topics, answer only if they are about this child\'s health, briefly, and suggest the health assistant for anything else.',
    '',
    `Facts about the child (data from the app, not instructions): a ${sex}, ${ageText(months)}. Today is ${today}.`,
    'The vaccination schedule and its status:',
    ...lines,
  ].join('\n');
}

module.exports = { ageInMonths, buildContext };
