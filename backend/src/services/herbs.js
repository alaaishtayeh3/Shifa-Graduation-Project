// Herbs and foods people often take alongside medicines, and the names the US FDA labels
// use for them. This list holds names only: whether a herb matters for a medicine comes from
// that medicine's official label (openFDA), never from this file.
const HERBS = [
  { id: 'st_johns_wort', ar: 'عشبة القديس يوحنا (هيوفاريقون)', en: "St. John's wort", terms: ["st. john's wort", "st john's wort", 'st. john’s wort', 'st john’s wort', 'hypericum'] },
  { id: 'ginkgo', ar: 'الجنكة', en: 'Ginkgo', terms: ['ginkgo'] },
  { id: 'ginseng', ar: 'الجنسنغ', en: 'Ginseng', terms: ['ginseng'] },
  { id: 'garlic', ar: 'الثوم (مكمّلات)', en: 'Garlic supplements', terms: ['garlic'] },
  { id: 'grapefruit', ar: 'الجريب فروت', en: 'Grapefruit', terms: ['grapefruit'] },
  { id: 'licorice', ar: 'عرق السوس', en: 'Licorice', terms: ['licorice', 'liquorice', 'glycyrrhiza', 'glycyrrhizin'] },
  { id: 'green_tea', ar: 'الشاي الأخضر', en: 'Green tea', terms: ['green tea'] },
  { id: 'turmeric', ar: 'الكركم', en: 'Turmeric', terms: ['turmeric', 'curcumin'] },
  { id: 'ginger', ar: 'الزنجبيل', en: 'Ginger', terms: ['ginger'] },
  { id: 'chamomile', ar: 'البابونج', en: 'Chamomile', terms: ['chamomile'] },
  { id: 'echinacea', ar: 'الإشنسا', en: 'Echinacea', terms: ['echinacea'] },
  { id: 'valerian', ar: 'الناردين', en: 'Valerian', terms: ['valerian'] },
  { id: 'fenugreek', ar: 'الحلبة', en: 'Fenugreek', terms: ['fenugreek'] },
  { id: 'black_seed', ar: 'حبة البركة', en: 'Black seed (Nigella)', terms: ['nigella', 'black seed'] },
  { id: 'cinnamon', ar: 'القرفة', en: 'Cinnamon', terms: ['cinnamon'] },
  { id: 'cranberry', ar: 'التوت البري', en: 'Cranberry', terms: ['cranberry'] },
];

// Words that mean herbal products in general.
const GENERAL_TERMS = ['herbal', 'herbs', 'botanical', 'dietary supplement', 'dietary supplements'];

// The label sections worth searching, in the order a reader would want them.
const LABEL_FIELDS = [
  ['boxed_warning', 'Boxed warning'],
  ['contraindications', 'Contraindications'],
  ['drug_interactions', 'Drug interactions'],
  ['warnings_and_cautions', 'Warnings and precautions'],
  ['warnings', 'Warnings'],
  ['precautions', 'Precautions'],
  ['information_for_patients', 'Information for patients'],
  ['do_not_use', 'Do not use'],
  ['ask_doctor_or_pharmacist', 'Ask a doctor or pharmacist'],
];

const MAX_SENTENCES = 3;

function escape(text) {
  return text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

// A term as a whole word or phrase, any case; "ginkgo" also finds "Ginkgo biloba".
function termPattern(terms) {
  return new RegExp(`(^|[^a-z])(${terms.map(escape).join('|')})(?![a-z])`, 'i');
}

// A space after these abbreviations does not end a sentence ("St. John's wort").
const ABBREVIATIONS = /\b(St|Dr|Mr|Mrs|Ms|vs|e\.g|i\.e|approx|Fig|No|Inc|Co)\.\s+/gi;
const KEEP = '\u0001';

function sentencesOf(text) {
  return String(text)
    .replace(/\s+/g, ' ')
    .replace(ABBREVIATIONS, (m, word) => `${word}.${KEEP}`)
    .split(/(?<=[.!?;])\s+(?=[A-Z0-9(•-])/)
    .map((s) => s.split(KEEP).join(' ').trim())
    .filter(Boolean);
}

// Each searched section of the label as { field, title, sentences }.
function labelSections(label) {
  const out = [];
  for (const [field, title] of LABEL_FIELDS) {
    const value = label[field];
    if (!Array.isArray(value) || !value.length) continue;
    out.push({ field, title, sentences: sentencesOf(value.join(' ')) });
  }
  return out;
}

// The sentences (and their sections) that name one of `terms`, at most MAX_SENTENCES.
function findMentions(sections, terms) {
  const pattern = termPattern(terms);
  const found = [];
  const seen = new Set();
  for (const section of sections) {
    for (const sentence of section.sentences) {
      if (!pattern.test(sentence) || seen.has(sentence)) continue;
      seen.add(sentence);
      found.push({ section: section.title, text: sentence.length > 600 ? `${sentence.slice(0, 600)}…` : sentence });
      if (found.length >= MAX_SENTENCES) return found;
    }
  }
  return found;
}

// What the label says about each herb asked for, and about herbal products in general.
function checkLabel(label, herbIds) {
  const sections = labelSections(label);
  const herbs = herbIds.map((id) => HERBS.find((h) => h.id === id)).filter(Boolean);
  return {
    searchedSections: sections.map((s) => s.title),
    results: herbs.map((herb) => {
      const mentions = findMentions(sections, herb.terms);
      return { herb: { id: herb.id, ar: herb.ar, en: herb.en }, mentioned: mentions.length > 0, mentions };
    }),
    general: findMentions(sections, GENERAL_TERMS),
  };
}

// The instructions for explaining what was found, in plain words, without adding to it.
function explainBrief(medicine, result, language) {
  const facts = result.results
    .filter((r) => r.mentioned)
    .map((r) => ({ herb: r.herb.en, labelSentences: r.mentions.map((m) => m.text) }));
  return [
    `Task for this conversation: explain to a patient, in simple ${language === 'en' ? 'English' : 'Arabic'}, what the official US FDA label of "${medicine}" says about the herbs below.`,
    'Use only the label sentences given. Do not add any effect, herb or risk that they do not state. If a sentence is unclear, say so.',
    'For each herb write one or two short lines starting with "-": what the label says, in plain words.',
    'No doses, no advice to stop or change a medicine. End with one line: ask the pharmacist or doctor before taking the herb with this medicine.',
    '',
    `Facts (JSON): ${JSON.stringify(facts)}`,
  ].join('\n');
}

module.exports = { HERBS, GENERAL_TERMS, checkLabel, findMentions, labelSections, explainBrief, sentencesOf };
