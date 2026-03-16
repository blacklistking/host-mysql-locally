-- Runs once on first container start (when mysql_data volume is empty)
-- Re-running requires: docker compose down -v  (destroys data — be careful)

-- Ensure DB exists (may already exist from env var, but idempotent)
CREATE DATABASE IF NOT EXISTS `appsheet_db`
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE `appsheet_db`;

-- Least-privilege user for AppSheet (SELECT, INSERT, UPDATE, DELETE only)
-- Root password comes from MYSQL_ROOT_PASSWORD env var
CREATE USER IF NOT EXISTS 'appsheet_user'@'%'
  IDENTIFIED WITH mysql_native_password BY '${MYSQL_PASSWORD}';

GRANT SELECT, INSERT, UPDATE, DELETE
  ON `appsheet_db`.*
  TO 'appsheet_user'@'%';

FLUSH PRIVILEGES;

-- Sample table — delete or replace with your own schema
CREATE TABLE IF NOT EXISTS contacts (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name        VARCHAR(100) NOT NULL,
  email       VARCHAR(150) NOT NULL UNIQUE,
  phone       VARCHAR(30),
  created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at  DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Sample rows so AppSheet has something to read on first connect
INSERT IGNORE INTO contacts (name, email, phone) VALUES
  ('Alice Example',  'alice@example.com',  '+1-555-0101'),
  ('Bob Example',    'bob@example.com',    '+1-555-0102');
