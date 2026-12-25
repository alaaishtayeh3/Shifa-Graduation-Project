const { Router } = require('express');

const { requireAuth } = require('../middleware/auth');
const rateLimit = require('../middleware/rateLimit');
const ai = require('../services/healthAssistant');
const meals = require('../services/mealAssistant');
const { mealPhotoUpload, prescriptionReadUpload, looksLike } = require('../middleware/upload');
const reader = require('../services/prescriptionReader');

// The health assistant chat. Signed-in patients only, so the cost can be limited per person.
const router = Router();

router.use(requireAuth);

// Whether the real model is connected, so the app can say when it is showing a demo reply.
router.get('/status', (req, res) => {
  res.json({
    provider: ai.provider(),
    mealProvider: meals.provider(),
    prescriptionProvider: reader.provider(),
    dailyLimit: ai.dailyLimit(),
    maxMessageLength: ai.MAX_CHARS,
  });
});

router.post('/chat', rateLimit({ windowMs: 60 * 1000, max: 12 }), async (req, res) => {
  const checked = ai.validateMessages(req.body && req.body.messages);
  if (checked.error) return res.status(400).json({ error: checked.error });
  const language = req.body.language === 'en' ? 'en' : 'ar';

  // Emergencies are answered for free and never count against the daily limit.
  const last = checked.messages[checked.messages.length - 1].content;
  if (!ai.detectEmergency(last) && !ai.takeQuota(req.user.id)) {
    return res.status(429).json({
      error: 'You have reached today\'s limit for the assistant. Please come back tomorrow, or ask a pharmacist.',
    });
  }

  try {
    res.json(await ai.reply({ messages: checked.messages, language }));
  } catch (err) {
    if (err instanceof ai.AssistantError) return res.status(err.status).json({ error: err.message });
    throw err;
  }
});


// The meal assistant: one photo (field "photo"), optional "conditions" (comma separated keys)
// and "note". Shares the assistant's daily limit.
router.post('/meal', rateLimit({ windowMs: 60 * 1000, max: 8 }), (req, res, next) => {
  mealPhotoUpload(req, res, async (uploadErr) => {
    if (uploadErr) return next(uploadErr);
    try {
      if (!req.file) return res.status(400).json({ error: 'Send a photo of the meal' });
      if (!looksLike(req.file.buffer, req.file.mimetype)) {
        return res.status(400).json({ error: 'The file is not a valid JPG or PNG image' });
      }
      const fields = meals.validateFields(req.body);
      if (fields.error) return res.status(400).json({ error: fields.error });
      if (!ai.takeQuota(req.user.id)) {
        return res.status(429).json({
          error: 'You have reached today\'s limit for the assistant. Please come back tomorrow, or ask a pharmacist.',
        });
      }
      res.json(await meals.analyse({ image: req.file.buffer, mimeType: req.file.mimetype, ...fields }));
    } catch (err) {
      if (err instanceof ai.AssistantError) return res.status(err.status).json({ error: err.message });
      next(err);
    }
  });
});

// Reading a prescription: one photo or PDF (field "photo") and "language". Returns the
// medicines read, each matched to the catalogue. Shares the assistant's daily limit.
router.post('/prescription', rateLimit({ windowMs: 60 * 1000, max: 8 }), (req, res, next) => {
  prescriptionReadUpload(req, res, async (uploadErr) => {
    if (uploadErr) return next(uploadErr);
    try {
      if (!req.file) return res.status(400).json({ error: 'Send a photo or PDF of the prescription' });
      if (!looksLike(req.file.buffer, req.file.mimetype)) {
        return res.status(400).json({ error: 'The file is not a valid JPG, PNG or PDF' });
      }
      if (!ai.takeQuota(req.user.id)) {
        return res.status(429).json({
          error: 'You have reached today\'s limit for the assistant. Please come back tomorrow, or ask a pharmacist.',
        });
      }
      const language = req.body && req.body.language === 'en' ? 'en' : 'ar';
      res.json(await reader.read({ file: req.file.buffer, mimeType: req.file.mimetype, language }));
    } catch (err) {
      if (err instanceof ai.AssistantError) return res.status(err.status).json({ error: err.message });
      next(err);
    }
  });
});

module.exports = router;
