const pool = require('../config/db');

// The platform-wide rules and their values when the administrator has not chosen.
const DEFAULTS = {
  acceptApplications: true,
  deliveryEnabled: true,
  donationsOpen: true,
  maintenanceMode: false,
};

async function loadSettings(db = pool) {
  const [rows] = await db.query('SELECT name, value FROM platform_settings');
  const settings = { ...DEFAULTS };
  for (const { name, value } of rows) {
    if (name in DEFAULTS) settings[name] = !!value;
  }
  return settings;
}

module.exports = { DEFAULTS, loadSettings };
