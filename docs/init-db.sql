-- ============================================================
-- monitoring — schema bootstrap + seed data
-- Used by docker-compose (mysql docker-entrypoint-initdb.d).
-- Idempotent (IF NOT EXISTS); the backend also runs Hibernate
-- ddl-auto=update which reconciles any missing columns.
-- Enum columns are VARCHAR to match @Enumerated(EnumType.STRING).
-- ============================================================

CREATE DATABASE IF NOT EXISTS monitoring;
USE monitoring;

-- --- Users ---
CREATE TABLE IF NOT EXISTS users (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    password VARCHAR(255) NOT NULL
);

-- --- Devices ---
CREATE TABLE IF NOT EXISTS devices (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    description VARCHAR(255) NULL,
    critical_value DOUBLE NULL,
    lower_value DOUBLE NULL,
    type VARCHAR(50) NULL,
    delay BIGINT NULL,
    status VARCHAR(50) DEFAULT 'OFFLINE',
    last_checked TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- --- User <-> Device link (composite PK) ---
CREATE TABLE IF NOT EXISTS user_devices (
    user_id   BIGINT NOT NULL,
    device_id BIGINT NOT NULL,
    role VARCHAR(50) NOT NULL DEFAULT 'VIEWER',
    PRIMARY KEY (user_id, device_id),
    CONSTRAINT fk_ud_user   FOREIGN KEY (user_id)   REFERENCES users(id)   ON DELETE CASCADE,
    CONSTRAINT fk_ud_device FOREIGN KEY (device_id) REFERENCES devices(id) ON DELETE CASCADE
);

-- --- Sensor measurements ---
CREATE TABLE IF NOT EXISTS sensor_data (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    device_id BIGINT NOT NULL,
    timestamp DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    value DOUBLE NULL,
    CONSTRAINT fk_sd_device FOREIGN KEY (device_id) REFERENCES devices(id) ON DELETE CASCADE
);

-- --- Predicted measurements ---
CREATE TABLE IF NOT EXISTS predicted_sensor_data (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    device_id BIGINT NOT NULL,
    timestamp DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    value DOUBLE NULL,
    CONSTRAINT fk_psd_device FOREIGN KEY (device_id) REFERENCES devices(id) ON DELETE CASCADE
);

-- --- Incidents ---
CREATE TABLE IF NOT EXISTS incidents (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    created DATETIME DEFAULT CURRENT_TIMESTAMP,
    message VARCHAR(255) NOT NULL,
    status VARCHAR(50) DEFAULT 'UNRESOLVED',
    severity VARCHAR(50) NOT NULL
);

CREATE TABLE IF NOT EXISTS incident_devices (
    inc_id BIGINT NOT NULL,
    dev_id BIGINT NOT NULL,
    CONSTRAINT fk_inc_dev_device   FOREIGN KEY (dev_id) REFERENCES devices(id)  ON DELETE CASCADE,
    CONSTRAINT fk_inc_dev_incidents FOREIGN KEY (inc_id) REFERENCES incidents(id) ON DELETE CASCADE
);

-- --- Spring Session (custom table name "SESSION", see HttpSessionConfig) ---
CREATE TABLE IF NOT EXISTS SESSION (
    PRIMARY_ID CHAR(36) NOT NULL,
    SESSION_ID CHAR(36) NOT NULL,
    CREATION_TIME BIGINT NOT NULL,
    LAST_ACCESS_TIME BIGINT NOT NULL,
    MAX_INACTIVE_INTERVAL INT NOT NULL,
    EXPIRY_TIME BIGINT NOT NULL,
    PRINCIPAL_NAME VARCHAR(100),
    CONSTRAINT SESSION_PK PRIMARY KEY (PRIMARY_ID)
) ENGINE=InnoDB ROW_FORMAT=DYNAMIC;

CREATE UNIQUE INDEX SESSION_IX1 ON SESSION (SESSION_ID);
CREATE INDEX SESSION_IX2 ON SESSION (EXPIRY_TIME);
CREATE INDEX SESSION_IX3 ON SESSION (PRINCIPAL_NAME);

CREATE TABLE IF NOT EXISTS SESSION_ATTRIBUTES (
    SESSION_PRIMARY_ID CHAR(36) NOT NULL,
    ATTRIBUTE_NAME VARCHAR(200) NOT NULL,
    ATTRIBUTE_BYTES BLOB NOT NULL,
    CONSTRAINT SESSION_ATTRIBUTES_PK PRIMARY KEY (SESSION_PRIMARY_ID, ATTRIBUTE_NAME),
    CONSTRAINT SESSION_ATTRIBUTES_FK FOREIGN KEY (SESSION_PRIMARY_ID) REFERENCES SESSION(PRIMARY_ID) ON DELETE CASCADE
) ENGINE=InnoDB ROW_FORMAT=DYNAMIC;

CREATE TABLE IF NOT EXISTS persistent_logins (
    username varchar(64) not null,
    series varchar(64) primary key,
    token varchar(64) not null,
    last_used timestamp not null
);

-- --- Notifications ---
CREATE TABLE IF NOT EXISTS notifications (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT NOT NULL,
    telegram_chat_id VARCHAR(64) NOT NULL,
    type VARCHAR(50) NOT NULL,
    template TEXT NOT NULL,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

-- ============================================================
-- Sample data (password is bcrypt hash for the demo user)
-- ============================================================
INSERT INTO users (name, password)
VALUES ('Artem', '$2a$12$VcngKA3zL9DUcBJD7vBoautPX3fO84xm0JIucatVr3MA1XZI9rdn.');

-- Devices belong to a user via the user_devices link table (no user_id column on devices).
INSERT INTO devices (name, description, critical_value, lower_value, type, status) VALUES
    ('Temperature Sensor', 'Ambient temperature', 35.0, 5.0,  'TEMPERATURE', 'OK'),
    ('Humidity Sensor',    'Relative humidity',   60.0, 20.0, 'HUMIDITY',    'OK'),
    ('LPG Sensor',         'LPG concentration',   50.0, NULL, 'LPG',         'WARNING'),
    ('CH4 Sensor',         'Methane concentration',100.0, NULL,'CH4',        'OK'),
    ('Smoke Sensor',       'Smoke level',         100.0, NULL, 'SMOKE',      'OK');

-- Link every seeded device to the demo user (id = 1) as OWNER.
INSERT INTO user_devices (user_id, device_id, role)
SELECT 1, d.id, 'OWNER' FROM devices d;

INSERT INTO notifications (user_id, telegram_chat_id, template, type)
VALUES (1, '392872938',
        '🚨 Critical Incident Notification\r\n\r\nDear %{username}, \r\nYour sensor **{{device_name}}** has reported a critical value:\r\n\r\n- **Current Value:** {{current_value}}\r\n- **Min Threshold:** {{lower_value}}\r\n- **Max Threshold:** {{critical_value}}\r\n- **Status:** CRITICAL\r\n\r\n📍 **Device Location:** {{device_location}}  \r\n🕒 **Timestamp:** {{timestamp}}\r\n',
        'CRITICAL');
