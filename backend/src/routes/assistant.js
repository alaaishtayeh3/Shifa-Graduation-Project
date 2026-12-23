const { Router } = require('express');

const pool = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const rateLimit = require('../middleware/rateLimit');
const { fetchLabel, OpenFdaError } = require('../services/openfda');
const {
  NOT_IN_LABEL,
  UNCLEAR_QUESTION,
  SECTIONS,
  extractSections,
  matchSections,
  isPersonalQuestion,
  DISCLAIMER,
  PERSONAL_CAUTION,
} = require('../services/assistant');
const herbs = require('../services/herbs');
const ai = require('../services/healthAssistant');

// The medicine information assistant. It only quotes official FDA drug labels (openFDA);
// it never writes medical text of its own.
const router = Router();

router.use(requireAuth, rateLimit({ windowMs: 60 * 1000, max: 30 }));

// What to search openFDA for: a catalog medicine's generic name, or a name typed by the user.
// Answers with an error response and returns null when the medicine cannot be resolved.
async function resolveName({ medicineId, name }, res) {
  if (medicineId !== undefined && medicineId !== null) {
    const id = Number(medicineId);
    const [rows] = Number.isInteger(id)
      ? await pool.query('SELECT name, generic_name AS genericName FROM medicines WHERE id = ?', [id])
      : [[]];
    if (!rows.length) {
      res.status(404).json({ error: 'Medicine not found' });
      return null;
    }
    return { displayName: rows[0].name, query: rows[0].genericName };
  }
  if (typeof name === 'string' && name.trim() && name.trim().length <= 100) {
    return { displayName: name.trim(), query: name.trim() };
  }
  res.status(400).json({ error: 'Send a medicineId from the catalog, or a medicine name (up to 100 characters)' });
  return null;
}

// Looks up the label and answers with the shared response shape. `pick` chooses which of
// the label's sections to include; `extra()` (called after `pick`) adds more fields.
async function answer(res, target, pick, extra = () => ({})) {
  let found;
  try {
    found = await fetchLabel(target.query);
  } catch (err) {
    if (!(err instanceof OpenFdaError)) throw err;
    if (err.kind === 'not_found') {
      return res.status(404).json({
        error: `No official FDA label was found for "${target.query}". Try the English generic name.`,
      });
    }
    return res.status(503).json({ error: err.message });
  }

  const all = extractSections(found.label);
  const sections = pick(all);
  const labelId = found.label.set_id || found.label.id;
  return res.json({
    medicine: { name: target.displayName, searchedAs: found.term },
    source: {
      name: 'U.S. FDA drug label, via openFDA',
      url: 'https://open.fda.gov/apis/drug/label/',
      labelTitle: (found.label.openfda?.brand_name || [])[0] || null,
      labelEffectiveDate: found.label.effective_time || null,
      labelId: labelId || null,
      retrievedAt: found.retrievedAt,
    },
    disclaimer: DISCLAIMER,
    availableTopics: all.map((s) => ({ key: s.key, title: s.title })),
    sections,
    ...extra(),
  });
}

// GET /api/assistant/topics  -> the kinds of questions it can answer
router.get('/topics', (req, res) => {
  res.json(SECTIONS.map((s) => ({ key: s.key, title: s.title })));
});

// GET /api/assistant/medicines/:id   -> every section of the FDA label of a catalog medicine
// GET /api/assistant/medicines/:id?topic=side_effects   -> just that section
router.get('/medicines/:id', async (req, res, next) => {
  try {
    const target = await resolveName({ medicineId: req.params.id }, res);
    if (!target) return;
    const { topic } = req.query;
    if (topic !== undefined && !SECTIONS.some((s) => s.key === topic)) {
      return res.status(400).json({ error: `topic must be one of: ${SECTIONS.map((s) => s.key).join(', ')}` });
    }
    await answer(res, target, (all) => (topic ? all.filter((s) => s.key === topic) : all));
  } catch (err) {
    next(err);
  }
});

// GET /api/assistant/search?name=ibuprofen[&topic=dosage]   -> same, for any medicine name
router.get('/search', async (req, res, next) => {
  try {
    const target = await resolveName({ name: req.query.name }, res);
    if (!target) return;
    const { topic } = req.query;
    if (topic !== undefined && !SECTIONS.some((s) => s.key === topic)) {
      return res.status(400).json({ error: `topic must be one of: ${SECTIONS.map((s) => s.key).join(', ')}` });
    }
    await answer(res, target, (all) => (topic ? all.filter((s) => s.key === topic) : all));
  } catch (err) {
    next(err);
  }
});

// POST /api/assistant/ask  { medicineId | name, question }
// The question can be in English or Arabic. Returns the label sections that match it. When
// nothing matches it says so and lists what the label does cover, rather than guessing.
router.post('/ask', async (req, res, next) => {
  try {
    const { question } = req.body || {};
    if (typeof question !== 'string' || question.trim().length < 3 || question.length > 300) {
      return res.status(400).json({ error: 'question must be 3 to 300 characters' });
    }
    const target = await resolveName(req.body, res);
    if (!target) return;

    const personal = isPersonalQuestion(question);
    let missing = [];
    let shown = [];
    await answer(
      res,
      target,
      (all) => {
        const matched = matchSections(question, all);
        missing = matched.missing;
        shown = matched.sections.slice(0, 3);
        return shown;
      },
      () => ({
        question: question.trim(),
        ...(missing.length ? { notInLabel: missing } : {}),
        ...(!shown.length
          ? { message: missing.length ? NOT_IN_LABEL(missing.map((m) => m.title)) : UNCLEAR_QUESTION }
          : {}),
        ...(personal ? { caution: PERSONAL_CAUTION } : {}),
      }),
    );
  } catch (err) {
    next(err);
  }
});

// GET /api/assistant/herbs  -> the herbs and foods the check knows by name
router.get('/herbs', (req, res) => {
  res.json(herbs.HERBS.map(({ id, ar, en }) => ({ id, ar, en })));
});

// POST /api/assistant/herbs  { medicineId | name, herbs: ['ginkgo', ...], explain?, language? }
// Searches the medicine's whole official label for each herb by name. It reports what the
// label says and where; a herb the label does not name is "not mentioned", never "safe".
// With explain: true the AI assistant (when set up) restates the found sentences in plain words.
router.post('/herbs', async (req, res, next) => {
  try {
    const body = req.body || {};
    const ids = Array.isArray(body.herbs) ? [...new Set(body.herbs.filter((h) => typeof h === 'string'))] : [];
    if (!ids.length || ids.length > 8 || ids.some((id) => !herbs.HERBS.some((h) => h.id === id))) {
      return res.status(400).json({ error: `herbs must list 1 to 8 of: ${herbs.HERBS.map((h) => h.id).join(', ')}` });
    }
    const language = body.language === 'en' ? 'en' : 'ar';
    const target = await resolveName(body, res);
    if (!target) return;

    let found;
    try {
      found = await fetchLabel(target.query);
    } catch (err) {
      if (!(err instanceof OpenFdaError)) throw err;
      if (err.kind === 'not_found') {
        return res.status(404).json({
          error: `No official FDA label was found for "${target.query}". Try the English generic name.`,
        });
      }
      return res.status(503).json({ error: err.message });
    }

    const result = herbs.checkLabel(found.label, ids);
    const out = {
      medicine: { name: target.displayName, searchedAs: found.term },
      source: {
        name: 'U.S. FDA drug label, via openFDA',
        url: 'https://open.fda.gov/apis/drug/label/',
        labelEffectiveDate: found.label.effective_time || null,
        retrievedAt: found.retrievedAt,
      },
      disclaimer: DISCLAIMER,
      ...result,
    };

    if (body.explain === true && result.results.some((r) => r.mentioned)) {
      if (ai.provider() === 'demo') {
        out.explanation = null;
        out.explanationNote = 'The AI assistant is not set up, so only the label sentences are shown.';
      } else if (!ai.takeQuota(req.user.id)) {
        return res.status(429).json({ error: 'You have used today\'s assistant questions. Try again tomorrow.' });
      } else {
        try {
          const answer = await ai.reply({
            quick: true,
            messages: [{ role: 'user', content: language === 'en' ? 'Explain what the label says.' : 'اشرح لي ما تقوله النشرة.' }],
            language,
            extra: herbs.explainBrief(found.term, result, language),
          });
          out.explanation = answer.refused ? null : answer.reply;
        } catch (err) {
          if (!(err instanceof ai.AssistantError)) throw err;
          out.explanation = null;
          out.explanationNote = 'The AI assistant could not answer right now, so only the label sentences are shown.';
        }
      }
    }
    res.json(out);
  } catch (err) {
    next(err);
  }
});

module.exports = router;
