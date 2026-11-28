-- auth_db
INSERT IGNORE INTO auth_db.user_accounts (email, password_hash, role) VALUES
('alice.johnson@example.com', '$2a$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2uheWG/igi.', 'PATIENT'),
('bob.smith@example.com',     '$2a$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2uheWG/igi.', 'PATIENT'),
('carol.white@example.com',   '$2a$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2uheWG/igi.', 'PATIENT'),
('dr.patel@example.com',      '$2a$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2uheWG/igi.', 'PRACTITIONER'),
('dr.lee@example.com',        '$2a$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2uheWG/igi.', 'PRACTITIONER'),
('dr.nguyen@example.com',     '$2a$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2uheWG/igi.', 'PRACTITIONER');

-- patient_db
INSERT IGNORE INTO patient_db.patients (first_name, last_name, email, phone, date_of_birth, address) VALUES
('Alice', 'Johnson', 'alice.johnson@example.com', '+15555550101', '1990-03-15', '12 Maple Street, Boston, MA'),
('Bob',   'Smith',   'bob.smith@example.com',     '+15555550102', '1985-07-22', '45 Oak Avenue, Chicago, IL'),
('Carol', 'White',   'carol.white@example.com',   '+15555550103', '1995-11-08', '78 Pine Road, Austin, TX');

-- practitioner_db
INSERT IGNORE INTO practitioner_db.practitioners (first_name, last_name, email, specialization, available, busy, bio) VALUES
('Raj',   'Patel',  'dr.patel@example.com',  'Cardiology',       1, 0, 'Board-certified cardiologist with 15 years experience.'),
('Susan', 'Lee',    'dr.lee@example.com',    'Neurology',        1, 0, 'Specialist in neurological disorders and stroke care.'),
('Minh',  'Nguyen', 'dr.nguyen@example.com', 'General Practice', 1, 0, 'Family medicine physician focused on preventive care.');

-- appointment_db (patient IDs 6,7,8 = alice,bob,carol; practitioner IDs 1,2,3 = patel,lee,nguyen)
INSERT IGNORE INTO appointment_db.appointments (patient_id, practitioner_id, scheduled_at, duration_minutes, reason, status) VALUES
(6, 1, '2027-01-10 09:00:00', 30, 'Routine cardiac checkup',          'COMPLETED'),
(7, 2, '2027-01-11 10:30:00', 45, 'Headache and dizziness evaluation', 'COMPLETED'),
(8, 3, '2027-01-12 14:00:00', 30, 'Annual physical examination',       'COMPLETED'),
(6, 3, '2027-02-05 11:00:00', 30, 'Follow-up consultation',            'CONFIRMED'),
(7, 1, '2027-02-06 09:30:00', 30, 'Blood pressure monitoring',         'REQUESTED'),
(8, 2, '2027-02-07 15:00:00', 45, 'Migraine management review',        'REQUESTED');

-- prescription_db
INSERT IGNORE INTO prescription_db.prescriptions (patient_id, practitioner_id, appointment_id, medication, dosage, instructions, issued_at, expires_on) VALUES
(6, 1, 1, 'Atorvastatin', '20mg once daily',        'Take at bedtime with or without food.',       '2027-01-10 09:45:00', '2027-07-10'),
(7, 2, 2, 'Sumatriptan',  '50mg as needed',          'Take at onset of migraine, max 2 doses/day.', '2027-01-11 11:30:00', '2027-07-11'),
(8, 3, 3, 'Amoxicillin',  '500mg three times daily', 'Take with food, complete full course.',       '2027-01-12 14:45:00', '2027-01-22');

-- monitoring_db
INSERT INTO monitoring_db.vital_readings (patient_id, practitioner_id, appointment_id, heart_rate, systolic_pressure, diastolic_pressure, oxygen_saturation, temperature_celsius, recorded_at) VALUES
(6, 1, 1, 72,  118, 76, 98.5, 36.8, '2027-01-10 09:10:00'),
(6, 1, 1, 130, 185, 95, 87.0, 37.1, '2027-01-10 09:20:00'),
(7, 2, 2, 88,  125, 82, 96.0, 36.9, '2027-01-11 10:40:00'),
(8, 3, 3, 68,  110, 70, 99.0, 36.6, '2027-01-12 14:10:00');

INSERT INTO monitoring_db.monitoring_alerts (patient_id, practitioner_id, reading_id, metric, message, severity, status, created_at) VALUES
(6, 1, 2, 'HEART_RATE',        'Heart rate 130 bpm exceeds threshold of 120 bpm.',     'CRITICAL', 'OPEN',         '2027-01-10 09:20:00'),
(6, 1, 2, 'SYSTOLIC_PRESSURE', 'Systolic pressure 185 mmHg exceeds threshold of 180.', 'CRITICAL', 'ACKNOWLEDGED', '2027-01-10 09:20:00'),
(6, 1, 2, 'OXYGEN_SATURATION', 'Oxygen saturation 87% is below threshold of 92%.',     'CRITICAL', 'OPEN',         '2027-01-10 09:20:00');

-- verify
SELECT 'user_accounts' AS tbl, COUNT(*) AS cnt FROM auth_db.user_accounts
UNION ALL SELECT 'patients',       COUNT(*) FROM patient_db.patients
UNION ALL SELECT 'practitioners',  COUNT(*) FROM practitioner_db.practitioners
UNION ALL SELECT 'appointments',   COUNT(*) FROM appointment_db.appointments
UNION ALL SELECT 'prescriptions',  COUNT(*) FROM prescription_db.prescriptions
UNION ALL SELECT 'vital_readings', COUNT(*) FROM monitoring_db.vital_readings
UNION ALL SELECT 'alerts',         COUNT(*) FROM monitoring_db.monitoring_alerts;
