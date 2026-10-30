const express = require('express');
const cors = require('cors');
const helmet = require('helmet');

const routes = require('./routes');

const app = express();

// Behind a reverse proxy (nginx, a hosting platform) every request seems to come from the
// proxy, so the login rate limits would count all users together. Set TRUST_PROXY to the
// number of proxies in front of the server (usually 1) so the real client address is used.
if (process.env.TRUST_PROXY) app.set('trust proxy', Number(process.env.TRUST_PROXY) || 1);

// Standard security headers (and no "X-Powered-By: Express"). Prescription and donation
// photos are loaded by the app from another origin, so allow cross-origin reads of them.
app.use(helmet({ crossOriginResourcePolicy: { policy: 'cross-origin' } }));

// CORS_ORIGINS="https://shifa.example,https://admin.shifa.example" limits which websites may
// call the API from a browser. Unset, any origin is allowed, which is convenient in development.
const origins = (process.env.CORS_ORIGINS || '')
  .split(',')
  .map((o) => o.trim())
  .filter(Boolean);
app.use(cors(origins.length ? { origin: origins } : {}));
app.use(express.json());

app.use('/api', routes);

app.use((req, res) => {
  res.status(404).json({ error: 'Not found' });
});

// eslint-disable-next-line no-unused-vars
app.use((err, req, res, next) => {
  // Upload problems (wrong type, too large) are the client's fault.
  if (err.status === 400 || err.name === 'MulterError') {
    return res.status(400).json({
      error: err.code === 'LIMIT_FILE_SIZE' ? 'File is too large (max 5 MB)' : err.message,
    });
  }
  // A request body that is not valid JSON.
  if (err.type === 'entity.parse.failed') {
    return res.status(400).json({ error: 'The request body is not valid JSON' });
  }
  console.error(err);
  res.status(500).json({ error: 'Internal server error' });
});

module.exports = app;
