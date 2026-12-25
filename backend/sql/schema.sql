CREATE DATABASE IF NOT EXISTS shifa CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE shifa;

CREATE TABLE IF NOT EXISTS users (
  id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(120) NOT NULL,
  email VARCHAR(190) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  role ENUM('patient', 'pharmacy_admin', 'platform_admin') NOT NULL DEFAULT 'patient',
  phone VARCHAR(30) NULL,
  date_of_birth DATE NULL,
  avatar_url VARCHAR(2048) NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Patient address book. A generated nullable key makes a single default address
-- enforceable by a UNIQUE index while allowing any number of non-default addresses.
CREATE TABLE IF NOT EXISTS user_addresses (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  label ENUM('home', 'work', 'other') NOT NULL,
  city VARCHAR(120) NOT NULL,
  area VARCHAR(120) NOT NULL,
  neighborhood VARCHAR(120) NOT NULL,
  street VARCHAR(180) NOT NULL,
  building_details VARCHAR(500) NULL,
  delivery_instructions VARCHAR(500) NULL,
  latitude DECIMAL(10, 7) NULL,
  longitude DECIMAL(10, 7) NULL,
  is_default BOOLEAN NOT NULL DEFAULT FALSE,
  default_user_id INT GENERATED ALWAYS AS (
    CASE WHEN is_default THEN user_id ELSE NULL END
  ) STORED,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_user_addresses_default (default_user_id),
  KEY ix_user_addresses_owner_created (user_id, created_at, id),
  CONSTRAINT chk_user_addresses_coordinates_pair CHECK (
    (latitude IS NULL AND longitude IS NULL) OR
    (latitude IS NOT NULL AND longitude IS NOT NULL)
  ),
  CONSTRAINT chk_user_addresses_latitude CHECK (
    latitude IS NULL OR latitude BETWEEN -90 AND 90
  ),
  CONSTRAINT chk_user_addresses_longitude CHECK (
    longitude IS NULL OR longitude BETWEEN -180 AND 180
  ),
  CONSTRAINT fk_user_addresses_user FOREIGN KEY (user_id)
    REFERENCES users(id) ON DELETE RESTRICT
);

-- One durable notification preference row per account. Critical service updates and
-- medication reminders default on; promotional and availability messages default off.
CREATE TABLE IF NOT EXISTS user_notification_preferences (
  user_id INT NOT NULL PRIMARY KEY,
  order_updates BOOLEAN NOT NULL DEFAULT TRUE,
  medication_reminders BOOLEAN NOT NULL DEFAULT TRUE,
  medicine_availability BOOLEAN NOT NULL DEFAULT FALSE,
  promotions BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_notification_preferences_user FOREIGN KEY (user_id)
    REFERENCES users(id) ON DELETE CASCADE
);

-- Links a user to a Google or Facebook account. Social users get an unusable random password.
CREATE TABLE IF NOT EXISTS user_identities (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  provider ENUM('google', 'facebook') NOT NULL,
  provider_user_id VARCHAR(100) NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_identity (provider, provider_user_id),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS pharmacies (
  id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(160) NOT NULL,
  area VARCHAR(120) NOT NULL,
  admin_user_id INT NULL,
  UNIQUE KEY uq_pharmacies_admin_user (admin_user_id),
  FOREIGN KEY (admin_user_id) REFERENCES users(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS medicines (
  id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(160) NOT NULL,
  generic_name VARCHAR(160) NOT NULL,
  strength VARCHAR(160) NOT NULL,
  category VARCHAR(80) NOT NULL,
  requires_prescription BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE IF NOT EXISTS pharmacy_medicines (
  pharmacy_id INT NOT NULL,
  medicine_id INT NOT NULL,
  price DECIMAL(10, 2) NOT NULL,
  available BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (pharmacy_id, medicine_id),
  FOREIGN KEY (pharmacy_id) REFERENCES pharmacies(id) ON DELETE CASCADE,
  FOREIGN KEY (medicine_id) REFERENCES medicines(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS orders (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  pharmacy_id INT NOT NULL,
  fulfillment ENUM('pickup', 'delivery') NOT NULL,
  delivery_address VARCHAR(255) NULL,
  status ENUM('awaiting_prescription', 'pending', 'confirmed', 'preparing',
              'ready', 'out_for_delivery', 'completed', 'rejected', 'cancelled')
         NOT NULL DEFAULT 'pending',
  total DECIMAL(10, 2) NOT NULL,
  notes VARCHAR(500) NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(id),
  FOREIGN KEY (pharmacy_id) REFERENCES pharmacies(id)
);

CREATE TABLE IF NOT EXISTS order_items (
  id INT AUTO_INCREMENT PRIMARY KEY,
  order_id INT NOT NULL,
  medicine_id INT NOT NULL,
  quantity INT NOT NULL,
  unit_price DECIMAL(10, 2) NOT NULL,
  FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE,
  FOREIGN KEY (medicine_id) REFERENCES medicines(id)
);

CREATE TABLE IF NOT EXISTS prescriptions (
  id INT AUTO_INCREMENT PRIMARY KEY,
  order_id INT NOT NULL,
  user_id INT NOT NULL,
  file_name VARCHAR(100) NOT NULL,
  original_name VARCHAR(255) NOT NULL,
  mime_type VARCHAR(60) NOT NULL,
  status ENUM('pending', 'approved', 'rejected') NOT NULL DEFAULT 'pending',
  review_note VARCHAR(500) NULL,
  reviewed_by INT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  reviewed_at TIMESTAMP NULL,
  FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(id),
  FOREIGN KEY (reviewed_by) REFERENCES users(id) ON DELETE SET NULL
);

-- Extra columns on pharmacies (address, phone, coordinates, delivery_available)
-- and orders (delivery_area, delivery_fee) are added by sql/migrate.js, so that
-- databases created before they existed can be upgraded in place.

-- day_of_week follows JavaScript's Date.getDay(): 0 = Sunday ... 6 = Saturday.
CREATE TABLE IF NOT EXISTS pharmacy_hours (
  pharmacy_id INT NOT NULL,
  day_of_week TINYINT NOT NULL,
  opens TIME NULL,
  closes TIME NULL,
  is_closed BOOLEAN NOT NULL DEFAULT FALSE,
  PRIMARY KEY (pharmacy_id, day_of_week),
  FOREIGN KEY (pharmacy_id) REFERENCES pharmacies(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS delivery_zones (
  id INT AUTO_INCREMENT PRIMARY KEY,
  pharmacy_id INT NOT NULL,
  area VARCHAR(120) NOT NULL,
  fee DECIMAL(10, 2) NOT NULL DEFAULT 0,
  UNIQUE KEY uniq_zone (pharmacy_id, area),
  FOREIGN KEY (pharmacy_id) REFERENCES pharmacies(id) ON DELETE CASCADE
);

-- Patient medication reminders. medicine_id is optional so people can also
-- add a medicine that is not in the catalog (medicine_name is always filled).
CREATE TABLE IF NOT EXISTS medication_schedules (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  medicine_id INT NULL,
  medicine_name VARCHAR(160) NOT NULL,
  dosage VARCHAR(100) NULL,
  start_date DATE NOT NULL,
  end_date DATE NULL,
  doses_remaining INT NULL,
  notes VARCHAR(500) NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (medicine_id) REFERENCES medicines(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS schedule_times (
  schedule_id INT NOT NULL,
  dose_time TIME NOT NULL,
  PRIMARY KEY (schedule_id, dose_time),
  FOREIGN KEY (schedule_id) REFERENCES medication_schedules(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS dose_logs (
  id INT AUTO_INCREMENT PRIMARY KEY,
  schedule_id INT NOT NULL,
  dose_date DATE NOT NULL,
  dose_time TIME NOT NULL,
  status ENUM('taken', 'skipped') NOT NULL,
  logged_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uniq_dose (schedule_id, dose_date, dose_time),
  FOREIGN KEY (schedule_id) REFERENCES medication_schedules(id) ON DELETE CASCADE
);

-- One rating per completed order, written by the patient who placed it.
CREATE TABLE IF NOT EXISTS ratings (
  id INT AUTO_INCREMENT PRIMARY KEY,
  order_id INT NOT NULL UNIQUE,
  user_id INT NOT NULL,
  pharmacy_id INT NOT NULL,
  stars TINYINT NOT NULL,
  comment VARCHAR(500) NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (pharmacy_id) REFERENCES pharmacies(id) ON DELETE CASCADE
);

-- Medicines offered as donations. They are only reviewed here; nothing is handed over
-- through the app.
CREATE TABLE IF NOT EXISTS donations (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  medicine_name VARCHAR(160) NOT NULL,
  strength VARCHAR(100) NOT NULL,
  form VARCHAR(40) NOT NULL,
  quantity VARCHAR(60) NOT NULL,
  expiry_date DATE NOT NULL,
  storage_conditions VARCHAR(255) NULL,
  notes VARCHAR(500) NULL,
  approximate_area VARCHAR(120) NOT NULL,
  photo_file VARCHAR(100) NULL,
  photo_mime VARCHAR(60) NULL,
  status ENUM('pending_review', 'under_review', 'preliminarily_accepted', 'rejected')
         NOT NULL DEFAULT 'pending_review',
  review_note VARCHAR(500) NULL,
  reviewed_by INT NULL,
  reviewed_at TIMESTAMP NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (reviewed_by) REFERENCES users(id) ON DELETE SET NULL
);

-- Reward points. One row per event, and (reason, ref_id) is unique so the same completed
-- order or accepted donation can never be rewarded twice.
CREATE TABLE IF NOT EXISTS reward_points (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  points INT NOT NULL,
  reason ENUM('order_completed', 'donation_accepted') NOT NULL,
  ref_id INT NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uniq_reward (reason, ref_id),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

-- ---- Platform administration and pharmacy extras ----

-- On/off rules the platform administrator controls. A missing row means the default
-- in src/services/settings.js.
CREATE TABLE IF NOT EXISTS platform_settings (
  name VARCHAR(40) NOT NULL PRIMARY KEY,
  value BOOLEAN NOT NULL,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

-- What platform administrators did. The actor's name is copied so the entry still
-- reads correctly if the account is later removed.
CREATE TABLE IF NOT EXISTS audit_log (
  id INT AUTO_INCREMENT PRIMARY KEY,
  actor_id INT NULL,
  actor_name VARCHAR(120) NOT NULL,
  category ENUM('accounts', 'pharmacies', 'catalog', 'orders', 'content', 'support', 'settings') NOT NULL,
  action VARCHAR(60) NOT NULL,
  target VARCHAR(255) NOT NULL,
  is_deletion BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (actor_id) REFERENCES users(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS announcements (
  id INT AUTO_INCREMENT PRIMARY KEY,
  audience ENUM('all', 'patients', 'pharmacies') NOT NULL,
  title VARCHAR(80) NOT NULL,
  body VARCHAR(300) NOT NULL,
  created_by INT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS videos (
  id INT AUTO_INCREMENT PRIMARY KEY,
  title_ar VARCHAR(160) NOT NULL,
  title_en VARCHAR(160) NOT NULL,
  url VARCHAR(2048) NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS complaints (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  order_id INT NULL,
  pharmacy_id INT NULL,
  subject VARCHAR(120) NOT NULL,
  body VARCHAR(1000) NOT NULL,
  priority ENUM('low', 'normal', 'high') NOT NULL DEFAULT 'normal',
  status ENUM('open', 'in_progress', 'closed') NOT NULL DEFAULT 'open',
  reply VARCHAR(1000) NULL,
  handled_by INT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE SET NULL,
  FOREIGN KEY (pharmacy_id) REFERENCES pharmacies(id) ON DELETE SET NULL,
  FOREIGN KEY (handled_by) REFERENCES users(id) ON DELETE SET NULL
);

-- A patient asking to register a pharmacy. Approving it creates the pharmacy and
-- makes the applicant its manager.
CREATE TABLE IF NOT EXISTS pharmacy_applications (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  pharmacy_name VARCHAR(160) NOT NULL,
  area VARCHAR(120) NOT NULL,
  address VARCHAR(255) NOT NULL,
  phone VARCHAR(30) NOT NULL,
  license_number VARCHAR(60) NOT NULL,
  status ENUM('pending', 'approved', 'rejected') NOT NULL DEFAULT 'pending',
  review_note VARCHAR(500) NULL,
  reviewed_by INT NULL,
  reviewed_at TIMESTAMP NULL,
  pharmacy_id INT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (reviewed_by) REFERENCES users(id) ON DELETE SET NULL,
  FOREIGN KEY (pharmacy_id) REFERENCES pharmacies(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS pharmacy_services (
  pharmacy_id INT NOT NULL,
  service VARCHAR(30) NOT NULL,
  PRIMARY KEY (pharmacy_id, service),
  FOREIGN KEY (pharmacy_id) REFERENCES pharmacies(id) ON DELETE CASCADE
);

-- Health and beauty products. They are shown with their price; ordering them
-- through the app is not supported.
CREATE TABLE IF NOT EXISTS pharmacy_products (
  id INT AUTO_INCREMENT PRIMARY KEY,
  pharmacy_id INT NOT NULL,
  name VARCHAR(160) NOT NULL,
  category VARCHAR(30) NOT NULL,
  price DECIMAL(10, 2) NOT NULL,
  available BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (pharmacy_id) REFERENCES pharmacies(id) ON DELETE CASCADE
);

-- A patient's children, for the vaccination schedule. The schedule itself is data in
-- src/data/vaccine-schedule.json; only the doses that were given are stored.
CREATE TABLE IF NOT EXISTS children (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  name VARCHAR(100) NOT NULL,
  birth_date DATE NOT NULL,
  sex ENUM('female', 'male') NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  INDEX idx_children_user (user_id)
);

CREATE TABLE IF NOT EXISTS child_vaccinations (
  child_id INT NOT NULL,
  dose_code VARCHAR(40) NOT NULL,
  given_on DATE NOT NULL,
  note VARCHAR(255) NULL,
  PRIMARY KEY (child_id, dose_code),
  FOREIGN KEY (child_id) REFERENCES children(id) ON DELETE CASCADE
);

-- The health forum. A post by a patient waits for an administrator ('pending'); posts by
-- pharmacy managers and administrators are published straight away. Videos are links to
-- YouTube only.
CREATE TABLE IF NOT EXISTS forum_posts (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  category ENUM('tips', 'medicines', 'nutrition', 'children', 'chronic', 'general')
    NOT NULL DEFAULT 'general',
  title VARCHAR(150) NOT NULL,
  body TEXT NOT NULL,
  video_url VARCHAR(255) NULL,
  status ENUM('pending', 'published', 'rejected', 'removed') NOT NULL DEFAULT 'pending',
  review_note VARCHAR(255) NULL,
  reviewed_by INT NULL,
  reviewed_at TIMESTAMP NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (reviewed_by) REFERENCES users(id) ON DELETE SET NULL,
  INDEX idx_forum_posts_status (status, id)
);

CREATE TABLE IF NOT EXISTS forum_comments (
  id INT AUTO_INCREMENT PRIMARY KEY,
  post_id INT NOT NULL,
  user_id INT NOT NULL,
  body VARCHAR(1000) NOT NULL,
  status ENUM('visible', 'removed') NOT NULL DEFAULT 'visible',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (post_id) REFERENCES forum_posts(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  INDEX idx_forum_comments_post (post_id, id)
);

CREATE TABLE IF NOT EXISTS forum_likes (
  post_id INT NOT NULL,
  user_id INT NOT NULL,
  PRIMARY KEY (post_id, user_id),
  FOREIGN KEY (post_id) REFERENCES forum_posts(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS forum_reports (
  id INT AUTO_INCREMENT PRIMARY KEY,
  target_type ENUM('post', 'comment') NOT NULL,
  target_id INT NOT NULL,
  user_id INT NOT NULL,
  reason VARCHAR(255) NOT NULL,
  resolved BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_forum_report (target_type, target_id, user_id),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

-- Medicines a person keeps at home, with the date each one expires.
CREATE TABLE IF NOT EXISTS home_medicines (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  name VARCHAR(160) NOT NULL,
  strength VARCHAR(100) NULL,
  quantity VARCHAR(60) NULL,
  expiry_date DATE NOT NULL,
  notes VARCHAR(255) NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_home_medicines_user (user_id, expiry_date),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

-- Readings a person takes at home: blood sugar (mg/dL, with when it was taken),
-- blood pressure (value = systolic, value2 = diastolic), weight (kg), pulse.
CREATE TABLE IF NOT EXISTS health_readings (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  kind ENUM('glucose', 'blood_pressure', 'weight', 'heart_rate') NOT NULL,
  value DECIMAL(6, 1) NOT NULL,
  value2 DECIMAL(6, 1) NULL,
  context ENUM('fasting', 'after_meal', 'random') NULL,
  note VARCHAR(200) NULL,
  measured_at DATETIME NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_health_readings_user (user_id, kind, measured_at),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

-- "Tell me when it is back": medicines a person is waiting for.
CREATE TABLE IF NOT EXISTS medicine_watches (
  user_id INT NOT NULL,
  medicine_id INT NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id, medicine_id),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (medicine_id) REFERENCES medicines(id) ON DELETE CASCADE
);

-- "I forgot my password": there is no email service, so the request goes to a platform
-- administrator, who sets a temporary password and hands it over. One open request per account.
CREATE TABLE IF NOT EXISTS password_reset_requests (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  contact VARCHAR(120) NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  handled_at TIMESTAMP NULL,
  handled_by INT NULL,
  INDEX idx_password_reset_open (handled_at, created_at),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (handled_by) REFERENCES users(id) ON DELETE SET NULL
);
