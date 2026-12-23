// Turns an FDA label into named sections and picks the sections that answer a question.
// Answers are quotes from the label; nothing is paraphrased or generated.

const MAX_SECTION_CHARS = 2000;

// key, openFDA label fields (in order), titles, and words that point a question here
// (English, and Arabic after normalisation). Arabic keywords are single word stems on
// purpose: Arabic glues "ال" onto words ("الجانبية"), so two-word phrases rarely match.
// `strong` words count three times, so "الجرعة الزائدة" (overdose) beats plain "dose".
const SECTIONS = [
  {
    key: 'indications',
    fields: ['indications_and_usage', 'purpose'],
    title: { en: 'What it is used for', ar: 'دواعي الاستعمال' },
    keywords: ['used for', 'use for', 'what is it for', 'treat', 'indicat', 'purpose', 'why take', 'يستخدم', 'استخدام', 'استعمال', 'لعلاج', 'فايده', 'دواعي', 'لماذا', 'يعالج'],
  },
  {
    key: 'dosage',
    fields: ['dosage_and_administration', 'dosage_forms_and_strengths'],
    title: { en: 'Dosage and how to take it', ar: 'الجرعة وطريقة الاستعمال' },
    keywords: ['dose', 'dosage', 'how much', 'how often', 'how to take', 'how many', 'administration', 'جرعه', 'جرعات', 'كم حبه', 'كم مره', 'كيف اخذ', 'كيف استعمل', 'طريقه الاستعمال', 'كيف اتناول'],
  },
  {
    key: 'warnings',
    fields: ['boxed_warning', 'warnings', 'warnings_and_cautions', 'precautions', 'general_precautions'],
    title: { en: 'Warnings and precautions', ar: 'التحذيرات والاحتياطات' },
    keywords: ['warning', 'caution', 'precaution', 'careful', 'safe', 'danger', 'risk', 'تحذير', 'احتياط', 'خطر', 'خطير', 'امن', 'انتبه'],
  },
  {
    key: 'when_not_to_use',
    fields: ['contraindications', 'do_not_use', 'stop_use', 'ask_doctor', 'ask_doctor_or_pharmacist'],
    title: { en: 'When not to use it', ar: 'متى لا يُستخدم' },
    keywords: ['contraindic', 'should not', 'must not', 'do not use', 'not use', 'avoid', 'allerg', 'stop using', 'when to stop', 'موانع', 'ممنوع', 'لا يجب', 'لا يجوز', 'حساسيه', 'تجنب', 'متى اتوقف', 'متى لا'],
  },
  {
    key: 'side_effects',
    fields: ['adverse_reactions'],
    title: { en: 'Side effects', ar: 'الآثار الجانبية' },
    keywords: ['side effect', 'adverse', 'reaction', 'symptom', 'جانبي', 'اعراض', 'مضاعفات', 'ضار'],
  },
  {
    key: 'interactions',
    fields: ['drug_interactions'],
    title: { en: 'Interactions with other medicines', ar: 'التداخلات الدوائية' },
    keywords: ['interact', 'together with', 'mix', 'combine', 'with other', 'alcohol', 'تفاعل', 'تداخل', 'مع دواء', 'مع ادويه', 'ياخذ مع', 'خلط', 'كحول'],
  },
  {
    key: 'pregnancy',
    fields: ['pregnancy', 'pregnancy_or_breast_feeding', 'nursing_mothers', 'lactation', 'teratogenic_effects'],
    title: { en: 'Pregnancy and breastfeeding', ar: 'الحمل والرضاعة' },
    keywords: ['pregnan', 'breast', 'nursing', 'lactat', 'expecting', 'حمل', 'حامل', 'رضاعه', 'مرضع', 'ارضع', 'جنين'],
  },
  {
    key: 'children',
    fields: ['pediatric_use'],
    title: { en: 'Use in children', ar: 'الاستخدام للأطفال' },
    keywords: ['child', 'pediatric', 'kid', 'infant', 'baby', 'اطفال', 'طفل', 'رضيع', 'اولاد'],
  },
  {
    key: 'elderly',
    fields: ['geriatric_use'],
    title: { en: 'Use in older adults', ar: 'الاستخدام لكبار السن' },
    keywords: ['elderly', 'geriatric', 'older adult', 'old age', 'senior', 'كبار السن', 'مسن', 'عجوز', 'شيخوخه'],
  },
  {
    key: 'overdose',
    fields: ['overdosage'],
    title: { en: 'Overdose', ar: 'الجرعة الزائدة' },
    keywords: ['took too many', 'poison', 'افراط', 'اكثر من اللازم'],
    strong: ['overdose', 'too much', 'زائد', 'زايد', 'تسمم'],
  },
  {
    key: 'storage',
    fields: ['storage_and_handling', 'how_supplied', 'package_label_principal_display_panel'],
    title: { en: 'Storage and supply', ar: 'التخزين والتوريد' },
    keywords: ['store', 'storage', 'keep', 'fridge', 'refrigerat', 'expire', 'تخزين', 'حفظ', 'يحفظ', 'ثلاجه', 'انتهاء'],
  },
  {
    key: 'description',
    fields: ['description', 'active_ingredient', 'inactive_ingredient'],
    title: { en: 'Description and ingredients', ar: 'الوصف والمكونات' },
    keywords: ['ingredient', 'contains', 'made of', 'description', 'what is in', 'composition', 'مكونات', 'مادة فعاله', 'يحتوي', 'وصف', 'تركيب'],
  },
];

// Phrases that show the person is asking about their own situation.
const PERSONAL_PATTERNS = [
  'should i', 'can i take', 'may i', 'am i', 'my dose', 'my child', 'my son', 'my daughter', 'my baby',
  'هل يجب', 'هل استطيع', 'هل يمكنني', 'هل اقدر', 'هل ينفع', 'جرعتي', 'طفلي', 'ابني', 'ابنتي', 'انا',
];

// Lower case, no Arabic diacritics/tatweel, and one spelling for look-alike Arabic letters,
// so "الأطفال" and "الاطفال" (or "مرضعة" and "مرضعه") match the same keyword.
function normalise(text) {
  return String(text)
    .toLowerCase()
    .replace(/[ً-ٰٟـ]/g, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/\s+/g, ' ')
    .trim();
}

function tidy(text) {
  return String(text).replace(/\s+/g, ' ').trim();
}

// All sections the label has, in a fixed order.
function extractSections(label) {
  const sections = [];
  for (const def of SECTIONS) {
    const parts = [];
    for (const field of def.fields) {
      const value = label[field];
      if (Array.isArray(value)) parts.push(...value.map(tidy).filter(Boolean));
    }
    if (!parts.length) continue;

    let text = parts.join('\n\n');
    let truncated = false;
    if (text.length > MAX_SECTION_CHARS) {
      text = `${text.slice(0, MAX_SECTION_CHARS).trimEnd()}…`;
      truncated = true;
    }
    sections.push({ key: def.key, title: def.title, text, truncated });
  }
  return sections;
}

// The topics the question is about, best match first, split into the ones this label has
// (`sections`) and the ones it does not (`missing`). Many over-the-counter labels, for example,
// have no side-effects section; the caller can then say so instead of staying silent.
function matchSections(question, sections) {
  const q = ` ${normalise(question)} `;
  const hits = (words = []) => words.filter((k) => q.includes(normalise(k))).length;
  const ranked = SECTIONS.map((def) => ({ def, score: hits(def.keywords) + 3 * hits(def.strong) }))
    .filter((x) => x.score > 0)
    .sort((a, b) => b.score - a.score);

  const have = new Map(sections.map((s) => [s.key, s]));
  return {
    sections: ranked.filter((x) => have.has(x.def.key)).map((x) => have.get(x.def.key)),
    missing: ranked.filter((x) => !have.has(x.def.key)).map((x) => ({ key: x.def.key, title: x.def.title })),
  };
}

function isPersonalQuestion(question) {
  const q = ` ${normalise(question)} `;
  return PERSONAL_PATTERNS.some((p) => q.includes(` ${normalise(p)} `) || q.startsWith(normalise(p)));
}

const DISCLAIMER = {
  en: 'This information is copied from the official U.S. FDA drug label and is for education only. It is not medical advice and may differ from the leaflet of the medicine sold in Palestine. Ask your doctor or pharmacist before you take a medicine or change a dose.',
  ar: 'هذه المعلومات منقولة من النشرة الرسمية للدواء لدى إدارة الغذاء والدواء الأمريكية (FDA) وهي للتثقيف فقط. ليست نصيحة طبية وقد تختلف عن نشرة الدواء المباع في فلسطين. استشر طبيبك أو الصيدلي قبل تناول أي دواء أو تغيير الجرعة.',
};

const PERSONAL_CAUTION = {
  en: 'This looks like a question about your own situation. The label below is general information and cannot say what is right for you. Please ask your doctor or pharmacist.',
  ar: 'يبدو أن سؤالك يخص حالتك الشخصية. المعلومات أدناه عامة ولا يمكنها تحديد ما يناسبك. يرجى سؤال طبيبك أو الصيدلي.',
};

const NOT_IN_LABEL = (titles) => ({
  en: `The FDA label for this medicine has no section on: ${titles.map((t) => t.en).join(', ')}. Ask your pharmacist.`,
  ar: `لا تتضمن نشرة هذا الدواء لدى FDA قسمًا عن: ${titles.map((t) => t.ar).join('، ')}. اسأل الصيدلي.`,
});

const UNCLEAR_QUESTION = {
  en: 'I could not tell which topic you mean. Choose one of the available topics, or ask about one of them, for example "What are the side effects?"',
  ar: 'لم أفهم الموضوع الذي تقصده. اختر أحد المواضيع المتاحة أو اسأل عن أحدها، مثل: «ما هي الآثار الجانبية؟»',
};

module.exports = {
  normalise,
  NOT_IN_LABEL,
  UNCLEAR_QUESTION,
  SECTIONS,
  extractSections,
  matchSections,
  isPersonalQuestion,
  DISCLAIMER,
  PERSONAL_CAUTION,
};
