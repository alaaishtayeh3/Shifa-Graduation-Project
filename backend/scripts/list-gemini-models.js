// Lists the Gemini models your key can use for chat, so you can pick GEMINI_MODEL.
// Run: npm run ai-models   (needs GEMINI_API_KEY in backend/.env)
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '..', '.env') });

(async () => {
  if (!process.env.GEMINI_API_KEY) {
    console.error('GEMINI_API_KEY is empty in backend/.env');
    process.exit(1);
  }
  const response = await fetch('https://generativelanguage.googleapis.com/v1beta/models?pageSize=200', {
    headers: { 'x-goog-api-key': process.env.GEMINI_API_KEY },
  });
  const data = await response.json();
  if (!response.ok) {
    console.error(`Google answered ${response.status}: ${(data.error || {}).message || 'no details'}`);
    process.exit(1);
  }
  const usable = (data.models || []).filter((m) => (m.supportedGenerationMethods || []).includes('generateContent'));
  console.log('Models for chat (use the name after "models/" as GEMINI_MODEL):');
  for (const m of usable) console.log(`- ${m.name.replace(/^models\//, '')}   ${m.displayName || ''}`);
})().catch((err) => {
  console.error(err.message);
  process.exit(1);
});
