const fs = require('fs');

// Encrypted database connections, for a database on the internet (Aiven, TiDB Cloud...).
// Leave both settings empty for a local MySQL.
//   DB_SSL=true      encrypt and check the server against the usual public certificates.
//   DB_SSL_CA=...    the provider's CA certificate: either its text (starting with
//                    -----BEGIN CERTIFICATE-----) or the path of a file holding it.
function sslOption() {
  const ca = (process.env.DB_SSL_CA || '').trim();
  if (ca) {
    const pem = ca.startsWith('-----BEGIN') ? ca.replace(/\\n/g, '\n') : fs.readFileSync(ca, 'utf8');
    return { ca: pem, rejectUnauthorized: true };
  }
  if (/^(1|true|yes)$/i.test((process.env.DB_SSL || '').trim())) return { rejectUnauthorized: true };
  return undefined;
}

module.exports = { sslOption };
