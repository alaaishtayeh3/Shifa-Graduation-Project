// Creates a uniquely named throwaway database, runs the profile and auth-hardening E2E suites,
// then drops that test database. It never uses or migrates the configured application DB.
const fs = require('fs');
const path = require('path');
const { spawn } = require('child_process');
const mysql = require('mysql2/promise');

const ROOT = path.resolve(__dirname, '..');
require('dotenv').config({ path: path.join(ROOT, '.env') });

const database = `shifa_profile_test_${process.pid}_${Date.now().toString(36)}`;
const dbConfig = {
  host: process.env.DB_HOST || 'localhost',
  port: Number(process.env.DB_PORT) || 3306,
  user: process.env.DB_USER || 'root',
  password: process.env.DB_PASSWORD || '',
  multipleStatements: true,
};

function runMigration() {
  return new Promise((resolve, reject) => {
    const child = spawn(process.execPath, ['sql/migrate.js'], {
      cwd: ROOT,
      env: { ...process.env, DB_NAME: database },
      stdio: 'inherit',
    });
    child.once('error', reject);
    child.once('exit', (code) => resolve(code === null ? 1 : code));
  });
}

async function runSuite() {
  let created = false;
  let admin;
  let exitCode = 1;
  let stage = 'connect to MySQL';
  try {
    admin = await mysql.createConnection(dbConfig);
    await admin.query(
      `CREATE DATABASE \`${database}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci`,
    );
    created = true;

    const schema = fs.readFileSync(path.join(ROOT, 'sql', 'schema.sql'), 'utf8');
    const schemaMarker = 'USE shifa;';
    const markerIndex = schema.indexOf(schemaMarker);
    if (markerIndex < 0 || !schema.startsWith('CREATE DATABASE IF NOT EXISTS shifa')) {
      throw new Error('Unexpected schema.sql header; refusing to initialize a test database');
    }
    const addressStart = schema.indexOf('-- Patient address book.');
    const afterAddress = schema.indexOf('-- Links a user', addressStart);
    if (addressStart < 0 || afterAddress < 0) {
      throw new Error('Could not isolate the legacy schema fixture');
    }
    const legacySchema = schema.slice(0, addressStart) + schema.slice(afterAddress);
    stage = 'initialize legacy test schema';
    await admin.query(`USE \`${database}\``);
    await admin.query(legacySchema.slice(markerIndex + schemaMarker.length));
    // Emulate an existing installation whose users table predates these optional fields.
    const [existingUser] = await admin.query(
      `INSERT INTO users (name, email, password_hash, role)
       VALUES ('Migration Preservation Check', 'migration-check@profile-test.invalid', 'not-a-login-hash', 'patient')`,
    );
    await admin.query(
      'ALTER TABLE users DROP COLUMN avatar_url, DROP COLUMN date_of_birth, DROP COLUMN phone',
    );
    // The temporary fixture represents an existing Shifa database before the address migration.
    await admin.end();
    admin = null;

    stage = 'run first migration';
    if (await runMigration() !== 0) {
      throw new Error('First migration failed in isolated test database');
    }

    stage = 'seed address for repeat-migration check';
    const addressWriter = await mysql.createConnection({ ...dbConfig, database });
    const [testAddress] = await addressWriter.query(
      `INSERT INTO user_addresses (
         user_id, label, city, area, neighborhood, street, is_default
       ) VALUES (?, 'home', 'Test City', 'Test Area', 'Test Neighborhood', 'Test Street', TRUE)`,
      [existingUser.insertId],
    );
    await addressWriter.end();

    stage = 'run second migration';
    if (await runMigration() !== 0) {
      throw new Error('Second migration failed in isolated test database');
    }

    stage = 'verify repeated migration';
    const verifier = await mysql.createConnection({ ...dbConfig, database });
    const [profileColumns] = await verifier.query(
      `SELECT COLUMN_NAME FROM information_schema.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'users'
          AND COLUMN_NAME IN ('phone', 'date_of_birth', 'avatar_url')`,
    );
    const [preservedUsers] = await verifier.query(
      'SELECT id, name FROM users WHERE id = ?',
      [existingUser.insertId],
    );
    const [preservedAddresses] = await verifier.query(
      'SELECT id, user_id, is_default FROM user_addresses WHERE id = ?',
      [testAddress.insertId],
    );
    const [defaultIndexes] = await verifier.query(
      "SHOW INDEX FROM user_addresses WHERE Key_name = 'uq_user_addresses_default'",
    );
    const [preferenceIndexes] = await verifier.query(
      "SHOW INDEX FROM user_notification_preferences WHERE Key_name = 'PRIMARY'",
    );
    const [defaultPreferences] = await verifier.query(
      `SELECT order_updates, medication_reminders, medicine_availability, promotions
         FROM user_notification_preferences WHERE user_id = ?`,
      [existingUser.insertId],
    );
    await verifier.query(
      `UPDATE user_notification_preferences
          SET order_updates = FALSE, promotions = TRUE WHERE user_id = ?`,
      [existingUser.insertId],
    );
    await verifier.end();
    if (!preferenceIndexes.length || defaultPreferences.length !== 1 ||
      !defaultPreferences[0].order_updates || !defaultPreferences[0].medication_reminders ||
      defaultPreferences[0].medicine_availability || defaultPreferences[0].promotions) {
      throw new Error('Migration did not create the unique preference row key with expected defaults');
    }
    stage = 'verify preference preservation after repeated migration';
    const repeatVerifier = await mysql.createConnection({ ...dbConfig, database });
    const [preservedPreferences] = await repeatVerifier.query(
      `SELECT order_updates, medication_reminders, medicine_availability, promotions
         FROM user_notification_preferences WHERE user_id = ?`,
      [existingUser.insertId],
    );
    await repeatVerifier.end();
    if (preservedPreferences.length !== 1 || preservedPreferences[0].order_updates ||
      !preservedPreferences[0].promotions || !preservedPreferences[0].medication_reminders) {
      throw new Error('Repeated migration did not preserve notification preferences');
    }
    const addressVerifier = await mysql.createConnection({ ...dbConfig, database });
    let duplicateDefaultRejected = false;
    try {
      await addressVerifier.query(
        `INSERT INTO user_addresses (
           user_id, label, city, area, neighborhood, street, is_default
         ) VALUES (?, 'work', 'Test City', 'Test Area', 'Test Neighborhood', 'Another Street', TRUE)`,
        [existingUser.insertId],
      );
    } catch (err) {
      duplicateDefaultRejected = err.code === 'ER_DUP_ENTRY';
    }
    await addressVerifier.end();
    if (profileColumns.length !== 3) {
      throw new Error('Repeated migration did not leave all optional user profile columns present');
    }
    if (preservedUsers.length !== 1 || preservedUsers[0].name !== 'Migration Preservation Check') {
      throw new Error('Repeated migration did not preserve the existing user row');
    }
    if (
      preservedAddresses.length !== 1 ||
      preservedAddresses[0].user_id !== existingUser.insertId ||
      !preservedAddresses[0].is_default
    ) {
      throw new Error('Repeated migration did not preserve the test address');
    }
    if (!defaultIndexes.length || !duplicateDefaultRejected) {
      throw new Error('Database did not enforce one default address per user');
    }

    stage = 'run isolated API suites';
    const result = await new Promise((resolve, reject) => {
      const child = spawn(process.execPath, ['tests/run-all.js', 'addresses', 'profile', 'notification-preferences', 'change-password', 'hardening'], {
        cwd: ROOT,
        env: {
          ...process.env,
          DB_NAME: database,
          JWT_SECRET: 'isolated-profile-test-secret-123456789',
        },
        stdio: 'inherit',
      });
      child.once('error', reject);
      child.once('exit', (code) => resolve(code === null ? 1 : code));
    });
    exitCode = result;
  } catch (err) {
    console.error(`${stage}: ${err.sqlMessage || err.message}`);
  } finally {
    if (admin) await admin.end().catch(() => {});
    if (created) {
      let cleanup;
      try {
        cleanup = await mysql.createConnection(dbConfig);
        await cleanup.query(`DROP DATABASE \`${database}\``);
      } catch (err) {
        console.error(`Could not remove isolated test database ${database}: ${err.message}`);
        exitCode = 1;
      } finally {
        if (cleanup) await cleanup.end().catch(() => {});
      }
    }
  }
  process.exitCode = exitCode;
}

runSuite();
