require('dotenv').config();

// Login tokens are only as safe as this secret. Refuse to start with a missing or placeholder one.
const secret = process.env.JWT_SECRET;
if (!secret || secret === 'change-me' || secret.length < 16) {
  console.error(
    'JWT_SECRET is missing or too weak. Put a long random value in backend/.env, for example the output of:\n' +
      '  node -e "console.log(require(\'crypto\').randomBytes(32).toString(\'hex\'))"',
  );
  process.exit(1);
}

const app = require('./app');

const port = process.env.PORT || 3000;

app.listen(port, () => {
  console.log(`Shifa API listening on http://localhost:${port}`);
});

require('./services/bootstrapAdmin')
  .run()
  .catch((err) => console.error('Admin setup failed:', err.message));
