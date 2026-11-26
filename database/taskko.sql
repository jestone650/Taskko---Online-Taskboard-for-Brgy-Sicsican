-- TaskKo: Barangay Sicsican Online Taskboard
-- MySQL schema + demo data. Import in phpMyAdmin (or the app creates it automatically).
-- Generated 2026-11-23 19:50

CREATE DATABASE IF NOT EXISTS `taskko_db` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE `taskko_db`;

SET FOREIGN_KEY_CHECKS = 0;
DROP VIEW IF EXISTS `v_task_overview`;
DROP VIEW IF EXISTS `v_worker_leaderboard`;
DROP VIEW IF EXISTS `v_category_stats`;
DROP TABLE IF EXISTS `notifications`;
DROP TABLE IF EXISTS `messages`;
DROP TABLE IF EXISTS `conversations`;
DROP TABLE IF EXISTS `reviews`;
DROP TABLE IF EXISTS `payments`;
DROP TABLE IF EXISTS `bids`;
DROP TABLE IF EXISTS `tasks`;
DROP TABLE IF EXISTS `worker_skills`;
DROP TABLE IF EXISTS `skills`;
DROP TABLE IF EXISTS `categories`;
DROP TABLE IF EXISTS `verifications`;
DROP TABLE IF EXISTS `users`;
SET FOREIGN_KEY_CHECKS = 1;

CREATE TABLE users (
   user_id        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
   first_name     VARCHAR(50)  NOT NULL,
   last_name      VARCHAR(50)  NOT NULL,
   email          VARCHAR(120) NOT NULL UNIQUE,
   password_hash  VARCHAR(255) NOT NULL,
   role           ENUM('client','worker','admin') NOT NULL DEFAULT 'client',
   phone          VARCHAR(20),
   purok          VARCHAR(60),
   about          TEXT,
   is_active      TINYINT(1) NOT NULL DEFAULT 1,
   created_at     DATETIME NOT NULL,
   CONSTRAINT chk_users_email  CHECK (email LIKE '%_@_%._%'),
   CONSTRAINT chk_users_active CHECK (is_active IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE verifications (
   verification_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
   user_id         INT UNSIGNED NOT NULL,
   id_type         VARCHAR(60) NOT NULL,
   id_number       VARCHAR(60),
   clearance_no    VARCHAR(60) NOT NULL,
   status          ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
   remarks         VARCHAR(255),
   reviewed_by     INT UNSIGNED NULL,
   submitted_at    DATETIME NOT NULL,
   reviewed_at     DATETIME NULL,
   FOREIGN KEY (user_id)     REFERENCES users(user_id) ON DELETE CASCADE,
   FOREIGN KEY (reviewed_by) REFERENCES users(user_id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE categories (
   category_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
   name        VARCHAR(80) NOT NULL UNIQUE,
   description VARCHAR(255)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE skills (
   skill_id    INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
   category_id INT UNSIGNED NOT NULL,
   name        VARCHAR(60) NOT NULL UNIQUE,
   FOREIGN KEY (category_id) REFERENCES categories(category_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE worker_skills (
   user_id  INT UNSIGNED NOT NULL,
   skill_id INT UNSIGNED NOT NULL,
   PRIMARY KEY (user_id, skill_id),
   FOREIGN KEY (user_id)  REFERENCES users(user_id)   ON DELETE CASCADE,
   FOREIGN KEY (skill_id) REFERENCES skills(skill_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE tasks (
   task_id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
   client_id          INT UNSIGNED NOT NULL,
   category_id        INT UNSIGNED NOT NULL,
   title              VARCHAR(120) NOT NULL,
   description        TEXT,
   budget             DECIMAL(10,2) NOT NULL,
   urgency            ENUM('Flexible','This week','Tomorrow','Today','ASAP') NOT NULL DEFAULT 'Flexible',
   location           VARCHAR(100),
   payment_method     ENUM('cash','gcash','maya') NOT NULL DEFAULT 'cash',
   status             ENUM('open','bidding','in_progress','completed','cancelled') NOT NULL DEFAULT 'open',
   assigned_worker_id INT UNSIGNED NULL,
   agreed_price       DECIMAL(10,2) NULL,
   created_at         DATETIME NOT NULL,
   completed_at       DATETIME NULL,
   CONSTRAINT chk_tasks_budget CHECK (budget > 0),
   CONSTRAINT chk_tasks_price  CHECK (agreed_price IS NULL OR agreed_price > 0),
   FOREIGN KEY (client_id)          REFERENCES users(user_id) ON DELETE CASCADE,
   FOREIGN KEY (category_id)        REFERENCES categories(category_id),
   FOREIGN KEY (assigned_worker_id) REFERENCES users(user_id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE bids (
   bid_id     INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
   task_id    INT UNSIGNED NOT NULL,
   worker_id  INT UNSIGNED NOT NULL,
   amount     DECIMAL(10,2) NOT NULL,
   message    VARCHAR(255),
   status     ENUM('pending','accepted','rejected','withdrawn') NOT NULL DEFAULT 'pending',
   created_at DATETIME NOT NULL,
   UNIQUE (task_id, worker_id),
   CONSTRAINT chk_bids_amount CHECK (amount > 0),
   FOREIGN KEY (task_id)   REFERENCES tasks(task_id) ON DELETE CASCADE,
   FOREIGN KEY (worker_id) REFERENCES users(user_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE payments (
   payment_id   INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
   task_id      INT UNSIGNED NOT NULL UNIQUE,
   payer_id     INT UNSIGNED NOT NULL,
   payee_id     INT UNSIGNED NOT NULL,
   amount       DECIMAL(10,2) NOT NULL,
   method       ENUM('cash','gcash','maya') NOT NULL,
   reference_no VARCHAR(60),
   status       ENUM('pending','paid') NOT NULL DEFAULT 'paid',
   paid_at      DATETIME NOT NULL,
   CONSTRAINT chk_payments_amount CHECK (amount > 0),
   CONSTRAINT chk_payments_ref    CHECK (method = 'cash' OR (reference_no IS NOT NULL AND reference_no <> '')),
   FOREIGN KEY (task_id)  REFERENCES tasks(task_id) ON DELETE CASCADE,
   FOREIGN KEY (payer_id) REFERENCES users(user_id) ON DELETE CASCADE,
   FOREIGN KEY (payee_id) REFERENCES users(user_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE reviews (
   review_id   INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
   task_id     INT UNSIGNED NOT NULL,
   reviewer_id INT UNSIGNED NOT NULL,
   reviewee_id INT UNSIGNED NOT NULL,
   rating      TINYINT NOT NULL,
   comment     TEXT,
   created_at  DATETIME NOT NULL,
   UNIQUE (task_id, reviewer_id),
   CONSTRAINT chk_reviews_rating CHECK (rating BETWEEN 1 AND 5),
   FOREIGN KEY (task_id)     REFERENCES tasks(task_id) ON DELETE CASCADE,
   FOREIGN KEY (reviewer_id) REFERENCES users(user_id) ON DELETE CASCADE,
   FOREIGN KEY (reviewee_id) REFERENCES users(user_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE conversations (
   conversation_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
   client_id       INT UNSIGNED NOT NULL,
   worker_id       INT UNSIGNED NOT NULL,
   task_id         INT UNSIGNED NULL,
   created_at      DATETIME NOT NULL,
   UNIQUE (client_id, worker_id),
   FOREIGN KEY (client_id) REFERENCES users(user_id) ON DELETE CASCADE,
   FOREIGN KEY (worker_id) REFERENCES users(user_id) ON DELETE CASCADE,
   FOREIGN KEY (task_id)   REFERENCES tasks(task_id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE messages (
   message_id      INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
   conversation_id INT UNSIGNED NOT NULL,
   sender_id       INT UNSIGNED NOT NULL,
   body            TEXT NOT NULL,
   is_read         TINYINT(1) NOT NULL DEFAULT 0,
   sent_at         DATETIME NOT NULL,
   CONSTRAINT chk_messages_body CHECK (LENGTH(TRIM(body)) > 0),
   FOREIGN KEY (conversation_id) REFERENCES conversations(conversation_id) ON DELETE CASCADE,
   FOREIGN KEY (sender_id)       REFERENCES users(user_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE notifications (
   notification_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
   user_id         INT UNSIGNED NOT NULL,
   task_id         INT UNSIGNED NULL,
   type            VARCHAR(30) NOT NULL,
   message         VARCHAR(255) NOT NULL,
   is_read         TINYINT(1) NOT NULL DEFAULT 0,
   created_at      DATETIME NOT NULL,
   FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
   FOREIGN KEY (task_id) REFERENCES tasks(task_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_tasks_status   ON tasks(status);

CREATE INDEX idx_tasks_category ON tasks(category_id);

CREATE INDEX idx_bids_worker    ON bids(worker_id);

CREATE INDEX idx_msg_conv       ON messages(conversation_id);

CREATE INDEX idx_notif_user     ON notifications(user_id, is_read);

CREATE INDEX idx_reviews_target ON reviews(reviewee_id);

CREATE VIEW v_task_overview AS
SELECT t.task_id, t.title, c.name AS category,
       CONCAT(cl.first_name, ' ', cl.last_name) AS client,
       CONCAT(w.first_name, ' ', w.last_name)  AS worker,
       t.budget, t.agreed_price, t.status, t.created_at,
       (SELECT COUNT(*) FROM bids b WHERE b.task_id = t.task_id) AS bid_count
FROM tasks t
JOIN categories c  ON c.category_id = t.category_id
JOIN users cl      ON cl.user_id    = t.client_id
LEFT JOIN users w  ON w.user_id     = t.assigned_worker_id;

CREATE VIEW v_worker_leaderboard AS
SELECT u.user_id AS worker_id, CONCAT(u.first_name, ' ', u.last_name) AS worker, u.purok,
       (SELECT COUNT(*) FROM tasks t WHERE t.assigned_worker_id = u.user_id AND t.status = 'completed') AS jobs_completed,
       (SELECT COALESCE(SUM(p.amount), 0) FROM payments p WHERE p.payee_id = u.user_id)                  AS total_earned,
       (SELECT ROUND(AVG(r.rating), 2) FROM reviews r WHERE r.reviewee_id = u.user_id)                   AS avg_rating,
       (SELECT COUNT(*) FROM reviews r WHERE r.reviewee_id = u.user_id)                                  AS review_count
FROM users u
WHERE u.role = 'worker';

CREATE VIEW v_category_stats AS
SELECT c.category_id, c.name AS category, COUNT(t.task_id) AS total_tasks,
       SUM(CASE WHEN t.status = 'completed' THEN 1 ELSE 0 END) AS completed_tasks,
       ROUND(AVG(t.budget), 2) AS avg_budget
FROM categories c
LEFT JOIN tasks t ON t.category_id = c.category_id
GROUP BY c.category_id, c.name;

INSERT INTO `users` (`user_id`, `first_name`, `last_name`, `email`, `password_hash`, `role`, `phone`, `purok`, `about`, `is_active`, `created_at`) VALUES
(1, 'Brgy.', 'Admin', 'admin@sicsican.ph', '$2y$10$mlw6LfUrKHueIMSLVsofpe9J.KqucZ2cLUhh2noU//b5U55TnckMO', 'admin', '09170000000', 'Barangay Hall', 'Barangay Sicsican TaskKo administrator.', 1, '2026-09-24 19:50:32'),
(2, 'Maria', 'Reyes', 'maria@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09171234567', 'Purok 3', 'Working parent and homeowner.', 1, '2026-09-24 19:50:32'),
(3, 'Juan', 'Dela Cruz', 'juan@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09181112222', 'Purok 2', 'Experienced plumber and electrician with 5+ years in the community.', 1, '2026-09-24 19:50:32'),
(4, 'Carlo', 'Bueno', 'carlo@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09182223333', 'Purok 4', 'Fast and reliable errand runner. Has a motorcycle for quick deliveries.', 1, '2026-09-24 19:50:32'),
(5, 'Pedro', 'Santos', 'pedro@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09183334444', 'Purok 1', 'Skilled carpenter, also does painting and minor repairs.', 1, '2026-09-24 19:50:32'),
(6, 'Rolly', 'Manalo', 'rolly@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184445555', 'Purok 3', 'Licensed electrician, specializes in fan and appliance installation.', 1, '2026-09-24 19:50:32'),
(7, 'Bong', 'Torres', 'bong@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09185556666', 'Purok 5', 'Flexible worker — errands, cleaning and general household tasks.', 1, '2026-09-24 19:50:32'),
(8, 'Ana', 'Reyes', 'ana@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09186667777', 'Purok 2', 'Professional housekeeper with excellent reviews from Sicsican residents.', 1, '2026-09-24 19:50:32'),
(9, 'Lita', 'Mendoza', 'lita@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '', 'Purok 1', '', 1, '2026-09-24 19:50:32'),
(10, 'Rosa', 'Villanueva', 'rosa@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '', 'Purok 4', '', 1, '2026-09-24 19:50:32'),
(11, 'Tony', 'Cruz', 'tony@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '', 'Purok 2', 'Owner of a small sari-sari store.', 1, '2026-09-24 19:50:32'),
(12, 'Nena', 'Castro', 'nena@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '', 'Purok 5', '', 1, '2026-09-24 19:50:32'),
(13, 'Elena', 'Garcia', 'elena@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09173000100', 'Purok 1', '', 1, '2026-09-24 19:50:32'),
(14, 'Ramon', 'Aquino', 'ramon@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09173000137', 'Purok 2', '', 1, '2026-09-24 19:50:32'),
(15, 'Corazon', 'Bautista', 'corazon@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09173000174', 'Purok 3', '', 1, '2026-09-24 19:50:32'),
(16, 'Jose', 'Ramos', 'jose@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09173000211', 'Purok 4', '', 1, '2026-09-24 19:50:32'),
(17, 'Teresita', 'Flores', 'teresita@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09173000248', 'Purok 5', '', 1, '2026-09-24 19:50:32'),
(18, 'Mario', 'Navarro', 'mario@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09173000285', 'Purok 1', '', 1, '2026-09-24 19:50:32'),
(19, 'Gloria', 'Santiago', 'gloria@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09173000322', 'Purok 2', '', 1, '2026-09-24 19:50:32'),
(20, 'Danilo', 'Pascual', 'danilo@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09173000359', 'Purok 3', '', 1, '2026-09-24 19:50:32'),
(21, 'Luz', 'Domingo', 'luz@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09173000396', 'Purok 4', '', 1, '2026-09-24 19:50:32'),
(22, 'Ernesto', 'Lopez', 'ernesto@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09173000433', 'Purok 5', '', 1, '2026-09-24 19:50:32'),
(23, 'Marites', 'Salazar', 'marites@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09173000470', 'Purok 1', '', 1, '2026-09-24 19:50:32'),
(24, 'Rodel', 'Aguilar', 'rodel@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09173000507', 'Purok 2', '', 1, '2026-09-24 19:50:32'),
(25, 'Cecilia', 'Padilla', 'cecilia@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09173000544', 'Purok 3', '', 1, '2026-09-24 19:50:32'),
(26, 'Arnel', 'Soriano', 'arnel@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09173000581', 'Purok 4', '', 1, '2026-09-24 19:50:32'),
(27, 'Dolores', 'Ocampo', 'dolores@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'client', '09173000618', 'Purok 5', '', 1, '2026-09-24 19:50:32'),
(28, 'Ricardo', 'Fernandez', 'ricardo@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000100', 'Purok 1', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(29, 'Allan', 'Hernandez', 'allan@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000141', 'Purok 2', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(30, 'Jomar', 'Dizon', 'jomar@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000182', 'Purok 3', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(31, 'Leo', 'Estrada', 'leo@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000223', 'Purok 4', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(32, 'Mark', 'Valdez', 'mark@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000264', 'Purok 5', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(33, 'Nilo', 'Cabrera', 'nilo@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000305', 'Purok 1', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(34, 'Eddie', 'Mercado', 'eddie@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000346', 'Purok 2', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(35, 'Randy', 'Gutierrez', 'randy@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000387', 'Purok 3', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(36, 'Jun', 'Panganiban', 'jun@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000428', 'Purok 4', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(37, 'Aldrin', 'Robles', 'aldrin@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000469', 'Purok 5', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(38, 'Benjie', 'Lacson', 'benjie@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000510', 'Purok 1', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(39, 'Marlon', 'Rivera', 'marlon@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000551', 'Purok 2', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(40, 'Edwin', 'Tolentino', 'edwin@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000592', 'Purok 3', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(41, 'Gina', 'Marquez', 'gina@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000633', 'Purok 4', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(42, 'Joy', 'Dominguez', 'joy@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000674', 'Purok 5', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(43, 'Susan', 'Abad', 'susan@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000715', 'Purok 1', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(44, 'Rhea', 'Villar', 'rhea@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000756', 'Purok 2', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32'),
(45, 'Cherry', 'Alvarez', 'cherry@sicsican.ph', '$2y$10$cbuD3MrCauIcYFXnnEPzhuQRsGtOfwaFAe7dTFV8hx9kB7wVzNFmy', 'worker', '09184000797', 'Purok 3', 'Available for odd jobs around Barangay Sicsican.', 1, '2026-09-24 19:50:32');

INSERT INTO `verifications` (`verification_id`, `user_id`, `id_type`, `id_number`, `clearance_no`, `status`, `remarks`, `reviewed_by`, `submitted_at`, `reviewed_at`) VALUES
(1, 28, 'Student ID', 'STU-7028', 'BC-SIC-2025-001', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(2, 29, 'Student ID', 'STU-7029', 'BC-SIC-2025-002', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(3, 30, 'Student ID', 'STU-7030', 'BC-SIC-2025-003', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(4, 31, 'Student ID', 'STU-7031', 'BC-SIC-2025-004', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(5, 32, 'Student ID', 'STU-7032', 'BC-SIC-2025-005', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(6, 33, 'Student ID', 'STU-7033', 'BC-SIC-2025-006', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(7, 34, 'Student ID', 'STU-7034', 'BC-SIC-2025-007', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(8, 35, 'Student ID', 'STU-7035', 'BC-SIC-2025-008', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(9, 36, 'Student ID', 'STU-7036', 'BC-SIC-2025-009', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(10, 37, 'Student ID', 'STU-7037', 'BC-SIC-2025-010', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(11, 38, 'Student ID', 'STU-7038', 'BC-SIC-2025-011', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(12, 39, 'Student ID', 'STU-7039', 'BC-SIC-2025-012', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(13, 40, 'Student ID', 'STU-7040', 'BC-SIC-2025-013', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(14, 41, 'Student ID', 'STU-7041', 'BC-SIC-2025-014', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(15, 42, 'Student ID', 'STU-7042', 'BC-SIC-2025-015', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(16, 43, 'Student ID', 'STU-7043', 'BC-SIC-2025-016', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(17, 44, 'Student ID', 'STU-7044', 'BC-SIC-2025-017', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(18, 45, 'Student ID', 'STU-7045', 'BC-SIC-2025-018', 'rejected', 'ID not accepted - please submit a government-issued ID', 1, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(19, 3, 'PhilSys National ID', 'PSN-1201-3401', 'BC-SIC-2026-001', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(20, 4, 'PhilSys National ID', 'PSN-1202-3402', 'BC-SIC-2026-002', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(21, 5, 'PhilSys National ID', 'PSN-1203-3403', 'BC-SIC-2026-003', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(22, 6, 'PhilSys National ID', 'PSN-1204-3404', 'BC-SIC-2026-004', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(23, 7, 'Driver''s License', 'D02-19-004512', 'BC-SIC-2026-019', 'pending', NULL, NULL, '2026-11-22 19:50:32', NULL),
(24, 8, 'PhilSys National ID', 'PSN-1205-3405', 'BC-SIC-2026-005', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(25, 28, 'PhilSys National ID', 'PSN-1206-3406', 'BC-SIC-2026-006', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(26, 29, 'PhilSys National ID', 'PSN-1207-3407', 'BC-SIC-2026-007', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(27, 30, 'PhilSys National ID', 'PSN-1208-3408', 'BC-SIC-2026-008', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(28, 31, 'PhilSys National ID', 'PSN-1209-3409', 'BC-SIC-2026-009', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(29, 32, 'PhilSys National ID', 'PSN-1210-3410', 'BC-SIC-2026-010', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(30, 33, 'PhilSys National ID', 'PSN-1211-3411', 'BC-SIC-2026-011', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(31, 34, 'PhilSys National ID', 'PSN-1212-3412', 'BC-SIC-2026-012', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(32, 35, 'PhilSys National ID', 'PSN-1213-3413', 'BC-SIC-2026-013', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(33, 36, 'PhilSys National ID', 'PSN-1214-3414', 'BC-SIC-2026-014', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(34, 37, 'PhilSys National ID', 'PSN-1215-3415', 'BC-SIC-2026-015', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(35, 38, 'PhilSys National ID', 'PSN-1216-3416', 'BC-SIC-2026-016', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(36, 39, 'PhilSys National ID', 'PSN-1217-3417', 'BC-SIC-2026-017', 'pending', NULL, NULL, '2026-10-04 19:50:32', NULL),
(37, 40, 'PhilSys National ID', 'PSN-1218-3418', 'BC-SIC-2026-018', 'rejected', 'Clearance number not found in barangay records', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(38, 41, 'PhilSys National ID', 'PSN-1219-3419', 'BC-SIC-2026-019', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(39, 42, 'PhilSys National ID', 'PSN-1220-3420', 'BC-SIC-2026-020', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(40, 43, 'PhilSys National ID', 'PSN-1221-3421', 'BC-SIC-2026-021', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(41, 44, 'PhilSys National ID', 'PSN-1222-3422', 'BC-SIC-2026-022', 'pending', NULL, NULL, '2026-10-04 19:50:32', NULL),
(42, 45, 'PhilSys National ID', 'PSN-1223-3423', 'BC-SIC-2026-023', 'approved', 'Clearance verified at Barangay Hall', 1, '2026-10-04 19:50:32', '2026-10-05 19:50:32');

INSERT INTO `categories` (`category_id`, `name`, `description`) VALUES
(1, 'Home Maintenance & Repairs', 'AC cleaning, plumbing, minor electrical, carpentry'),
(2, 'Domestic & Household Help', 'Deep cleaning, laundry, lawn mowing, yard clearing'),
(3, 'Errands & Deliveries', 'Grocery runs, bill payments, document pickups'),
(4, 'Skill-Based Gigs', 'PC/phone troubleshooting, tutoring, event setup, design'),
(5, 'Pest Control', 'Termites, cockroaches, rats and mosquitoes'),
(6, 'Pet Care', 'Grooming, feeding, dog walking'),
(7, 'Gardening & Landscaping', 'Garden design, planting, pruning'),
(8, 'Moving & Hauling', 'Furniture moving, loading and unloading'),
(9, 'Vehicle Care & Washing', 'Car and tricycle washing, waxing'),
(10, 'Motorcycle Repair', 'Tune-ups, tire and chain repair'),
(11, 'Welding & Metalwork', 'Gates, grills, railings, repairs'),
(12, 'Masonry & Tiling', 'Concrete work, tile and floor installation'),
(13, 'Roofing & Waterproofing', 'Roof leaks, gutters, sealants'),
(14, 'Glass & Window Repair', 'Window panes, jalousies, screens'),
(15, 'Locksmith & Keys', 'Key duplication, lock repair and replacement'),
(16, 'Furniture Assembly', 'Cabinets, beds, shelves and tables'),
(17, 'Sewing & Tailoring', 'Alterations, uniforms, curtains'),
(18, 'Catering & Food Prep', 'Party food and handaan catering'),
(19, 'Baking & Pastry', 'Cakes, breads, kakanin to order'),
(20, 'Water Delivery', 'Refilling and delivery of drinking water'),
(21, 'Gas Tank Delivery', 'LPG refill pickup and delivery'),
(22, 'Childcare & Babysitting', 'Short-term supervision of children'),
(23, 'Elder Care', 'Companionship and light assistance'),
(24, 'Photography & Video', 'Events, portraits, short videos'),
(25, 'Tutoring & Review', 'Grade-school and high-school tutoring'),
(26, 'Computer & Internet Setup', 'Wi-Fi routers, printers, PCs'),
(27, 'CCTV & Security Install', 'Cameras, alarms, gate sensors'),
(28, 'Solar & Electrical Upgrade', 'Panel boards, solar lights, rewiring'),
(29, 'Event Hosting & Emcee', 'Programs, fiestas, birthdays'),
(30, 'Sound System Setup', 'Speakers, microphones, lights'),
(31, 'Tarpaulin & Printing', 'Layout and printing of tarpaulins and flyers'),
(32, 'Livestock & Poultry Care', 'Feeding and cleaning of pens and coops'),
(33, 'Farm Labor & Harvest', 'Planting and harvesting help'),
(34, 'Fishing & Boat Help', 'Boat checks, net mending, engine help'),
(35, 'Tricycle & Transport', 'Special trips and passenger service'),
(36, 'Waste Hauling & Clean-up', 'Garden waste, debris, clearing'),
(37, 'Painting & Murals', 'Wall murals, signage, sign painting'),
(38, 'Massage & Wellness', 'Home massage and hilot'),
(39, 'Hair & Beauty Services', 'Haircuts, styling, manicure'),
(40, 'Translation & Documentation', 'Document drafting, forms, translation');

INSERT INTO `skills` (`skill_id`, `category_id`, `name`) VALUES
(1, 1, 'Plumbing'),
(2, 1, 'Electrical Wiring'),
(3, 1, 'Aircon Cleaning'),
(4, 1, 'Carpentry'),
(5, 1, 'Painting'),
(6, 1, 'Appliance Installation'),
(7, 2, 'Deep Cleaning'),
(8, 2, 'Laundry'),
(9, 2, 'Lawn & Yard Care'),
(10, 2, 'Cooking'),
(11, 3, 'Grocery Runs'),
(12, 3, 'Deliveries'),
(13, 3, 'Bill Payments'),
(14, 4, 'PC & Phone Repair'),
(15, 4, 'Tutoring'),
(16, 4, 'Graphic Design'),
(17, 4, 'Event Setup'),
(18, 5, 'Pest Extermination'),
(19, 6, 'Pet Grooming'),
(20, 6, 'Dog Walking'),
(21, 7, 'Garden Landscaping'),
(22, 8, 'Furniture Moving'),
(23, 9, 'Car Wash'),
(24, 10, 'Motorcycle Tune-up'),
(25, 11, 'Welding'),
(26, 12, 'Masonry'),
(27, 12, 'Tile Installation'),
(28, 13, 'Roof Repair'),
(29, 14, 'Window Repair'),
(30, 15, 'Locksmithing'),
(31, 16, 'Furniture Assembly'),
(32, 17, 'Tailoring'),
(33, 18, 'Catering'),
(34, 19, 'Baking'),
(35, 20, 'Water Delivery'),
(36, 22, 'Babysitting'),
(37, 23, 'Elder Care Companion'),
(38, 24, 'Photography'),
(39, 24, 'Video Editing'),
(40, 26, 'Internet Setup'),
(41, 27, 'CCTV Installation'),
(42, 29, 'Emceeing'),
(43, 30, 'Sound System Operation'),
(44, 31, 'Tarpaulin Printing'),
(45, 32, 'Poultry Care');

INSERT INTO `worker_skills` (`user_id`, `skill_id`) VALUES
(3, 1),
(3, 2),
(3, 3),
(4, 11),
(4, 12),
(4, 13),
(5, 4),
(5, 5),
(6, 2),
(6, 6),
(7, 11),
(7, 7),
(7, 9),
(8, 7),
(8, 8),
(8, 10),
(28, 18),
(28, 32),
(29, 19),
(29, 33),
(30, 20),
(30, 34),
(31, 21),
(31, 35),
(32, 22),
(32, 36),
(33, 23),
(33, 37),
(34, 24),
(34, 38),
(35, 25),
(35, 39),
(36, 26),
(36, 40),
(37, 27),
(37, 41),
(38, 28),
(38, 42),
(39, 29),
(40, 30),
(41, 31),
(42, 32),
(43, 33),
(44, 34),
(45, 35);

INSERT INTO `tasks` (`task_id`, `client_id`, `category_id`, `title`, `description`, `budget`, `urgency`, `location`, `payment_method`, `status`, `assigned_worker_id`, `agreed_price`, `created_at`, `completed_at`) VALUES
(1, 2, 1, 'Fix leaking kitchen faucet', 'Kitchen faucet has been dripping for 2 days. Need a plumber ASAP. I have a spare washer.', 350, 'Today', 'Purok 3', 'gcash', 'bidding', NULL, NULL, '2026-11-23 14:50:32', NULL),
(2, 9, 2, 'General cleaning — 3-bedroom house', 'Thorough cleaning of a 3-bedroom house. Mops and brooms provided by homeowner.', 500, 'This week', 'Purok 1', 'cash', 'open', NULL, NULL, '2026-11-22 19:50:32', NULL),
(3, 2, 3, 'Grocery run — Robinsons Place Palawan', 'Pick up groceries from Robinsons. List will be shared via in-app chat.', 150, 'Today', 'Purok 3', 'cash', 'in_progress', 4, 150, '2026-11-23 13:50:32', NULL),
(4, 10, 1, 'Paint front yard fence (8 m)', 'Repaint wooden fence about 8 meters long. White paint will be provided by owner.', 600, 'Flexible', 'Purok 4', 'cash', 'open', NULL, NULL, '2026-11-21 19:50:32', NULL),
(5, 11, 1, 'Repair two wooden chairs', 'Two wooden chairs with loose legs. Simple carpentry work.', 200, 'This week', 'Purok 2', 'cash', 'in_progress', 5, 200, '2026-11-21 19:50:32', NULL),
(6, 2, 2, 'Mow front and back yard', 'Grass is overgrown in both yards. Please bring your own mower or trimmer.', 250, 'ASAP', 'Purok 3', 'cash', 'open', NULL, NULL, '2026-11-23 16:50:32', NULL),
(7, 12, 2, 'Set up small vegetable garden', 'Help setting up a 2×3 m vegetable plot in the backyard. Seeds provided.', 400, 'This week', 'Purok 5', 'cash', 'open', NULL, NULL, '2026-11-22 19:50:32', NULL),
(8, 2, 3, 'Deliver documents to City Hall', 'Deliver barangay documents to Puerto Princesa City Hall. Receipt required.', 200, 'Today', 'Purok 3', 'cash', 'completed', 4, 200, '2026-11-11 19:50:32', '2026-11-12 19:50:32'),
(9, 9, 1, 'Install ceiling fan in bedroom', 'Install one ceiling fan. Ladder will be provided.', 450, 'Tomorrow', 'Purok 1', 'maya', 'bidding', NULL, NULL, '2026-11-22 23:50:32', NULL),
(10, 2, 1, 'Aircon cleaning (1.5 HP window type)', 'Annual cleaning of bedroom aircon.', 550, 'This week', 'Purok 3', 'gcash', 'completed', 3, 500, '2026-10-29 19:50:32', '2026-10-31 19:50:32'),
(11, 9, 2, 'Deep clean kitchen and bathroom', 'Tiles, grout and sink deep clean.', 450, 'This week', 'Purok 1', 'cash', 'completed', 8, 450, '2026-11-14 19:50:32', '2026-11-15 19:50:32'),
(12, 10, 4, 'Fix slow Android phone', 'Phone is very slow and storage is full. Need help cleaning it up and backing up photos.', 180, 'Tomorrow', 'Purok 4', 'cash', 'open', NULL, NULL, '2026-11-23 12:50:32', NULL),
(13, 11, 4, 'Design a tarpaulin for my sari-sari store', 'Simple 3×2 ft tarpaulin layout with store name and prices. Print-ready file needed.', 300, 'Flexible', 'Purok 2', 'gcash', 'open', NULL, NULL, '2026-11-21 19:50:32', NULL),
(14, 10, 1, 'Unclog bathroom sink', 'Unclog bathroom sink — Barangay Sicsican.', 250, 'Flexible', 'Purok 1', 'cash', 'completed', 3, 250, '2026-09-26 19:50:32', '2026-09-27 19:50:32'),
(15, 17, 28, 'Replace broken outlet and breaker', 'Replace broken outlet and breaker — Barangay Sicsican.', 300, 'This week', 'Purok 2', 'gcash', 'completed', 31, 250, '2026-09-27 19:50:32', '2026-09-28 19:50:32'),
(16, 24, 13, 'Repair leaking roof near the kitchen', 'Repair leaking roof near the kitchen — Barangay Sicsican.', 1200, 'Tomorrow', 'Purok 3', 'maya', 'completed', 38, 1200, '2026-09-28 19:50:32', '2026-09-29 19:50:32'),
(17, 11, 27, 'Install 4 CCTV cameras', 'Install 4 CCTV cameras — Barangay Sicsican.', 1800, 'Today', 'Purok 4', 'cash', 'completed', 37, 1800, '2026-09-29 19:50:32', '2026-09-30 19:50:32'),
(18, 18, 11, 'Weld loose gate hinge', 'Weld loose gate hinge — Barangay Sicsican.', 500, 'ASAP', 'Purok 5', 'gcash', 'completed', 35, 450, '2026-09-30 19:50:32', '2026-10-01 19:50:32'),
(19, 25, 12, 'Tile bathroom floor (3 sqm)', 'Tile bathroom floor (3 sqm) — Barangay Sicsican.', 1500, 'Flexible', 'Purok 1', 'maya', 'completed', 37, 1500, '2026-10-02 19:50:32', '2026-10-03 19:50:32'),
(20, 12, 14, 'Replace cracked window glass', 'Replace cracked window glass — Barangay Sicsican.', 450, 'This week', 'Purok 2', 'cash', 'completed', 36, 450, '2026-10-03 19:50:32', '2026-10-04 19:50:32'),
(21, 19, 15, 'Duplicate house keys and fix door lock', 'Duplicate house keys and fix door lock — Barangay Sicsican.', 150, 'Tomorrow', 'Purok 3', 'gcash', 'completed', 43, 100, '2026-10-04 19:50:32', '2026-10-05 19:50:32'),
(22, 26, 16, 'Assemble two-door wardrobe', 'Assemble two-door wardrobe — Barangay Sicsican.', 400, 'Today', 'Purok 4', 'maya', 'completed', 41, 400, '2026-10-05 19:50:32', '2026-10-06 19:50:32'),
(23, 13, 17, 'Hem curtains and school uniforms', 'Hem curtains and school uniforms — Barangay Sicsican.', 350, 'ASAP', 'Purok 5', 'cash', 'completed', 42, 350, '2026-10-06 19:50:32', '2026-10-07 19:50:32'),
(24, 20, 18, 'Catering for 30 guests (birthday)', 'Catering for 30 guests (birthday) — Barangay Sicsican.', 2500, 'Flexible', 'Purok 1', 'gcash', 'completed', 29, 2450, '2026-10-08 19:50:32', '2026-10-09 19:50:32'),
(25, 27, 19, 'Bake a birthday cake', 'Bake a birthday cake — Barangay Sicsican.', 700, 'This week', 'Purok 2', 'maya', 'completed', 30, 700, '2026-10-09 19:50:32', '2026-10-10 19:50:32'),
(26, 14, 20, 'Refill and deliver 5 water containers', 'Refill and deliver 5 water containers — Barangay Sicsican.', 120, 'Tomorrow', 'Purok 3', 'cash', 'completed', 31, 120, '2026-10-10 19:50:32', '2026-10-11 19:50:32'),
(27, 21, 21, 'Deliver an LPG tank', 'Deliver an LPG tank — Barangay Sicsican.', 100, 'Today', 'Purok 4', 'gcash', 'completed', 31, 50, '2026-10-11 19:50:32', '2026-10-12 19:50:32'),
(28, 2, 22, 'Babysit two kids (evening)', 'Babysit two kids (evening) — Barangay Sicsican.', 400, 'ASAP', 'Purok 5', 'maya', 'completed', 32, 400, '2026-10-12 19:50:32', '2026-10-13 19:50:32'),
(29, 15, 23, 'Companion for my lola for a day', 'Companion for my lola for a day — Barangay Sicsican.', 600, 'Flexible', 'Purok 1', 'cash', 'completed', 33, 600, '2026-10-14 19:50:32', '2026-10-15 19:50:32'),
(30, 22, 24, 'Photographer for a baptism', 'Photographer for a baptism — Barangay Sicsican.', 1500, 'This week', 'Purok 2', 'gcash', 'completed', 34, 1450, '2026-10-15 19:50:32', '2026-10-16 19:50:32'),
(31, 9, 25, 'Tutor Grade 6 math (4 sessions)', 'Tutor Grade 6 math (4 sessions) — Barangay Sicsican.', 600, 'Tomorrow', 'Purok 3', 'maya', 'completed', 31, 600, '2026-10-16 19:50:32', '2026-10-17 19:50:32'),
(32, 16, 26, 'Set up home Wi-Fi router', 'Set up home Wi-Fi router — Barangay Sicsican.', 350, 'Today', 'Purok 4', 'cash', 'completed', 36, 350, '2026-10-17 19:50:32', '2026-10-18 19:50:32'),
(33, 23, 5, 'Pest control for the kitchen', 'Pest control for the kitchen — Barangay Sicsican.', 800, 'ASAP', 'Purok 5', 'gcash', 'completed', 28, 750, '2026-10-18 19:50:32', '2026-10-19 19:50:32'),
(34, 10, 6, 'Groom two dogs', 'Groom two dogs — Barangay Sicsican.', 400, 'Flexible', 'Purok 1', 'maya', 'completed', 29, 400, '2026-10-20 19:50:32', '2026-10-21 19:50:32'),
(35, 18, 7, 'Landscape the front garden', 'Landscape the front garden — Barangay Sicsican.', 900, 'This week', 'Purok 2', 'cash', 'completed', 31, 900, '2026-10-21 19:50:32', '2026-10-22 19:50:32'),
(36, 24, 8, 'Move sofa and cabinet to new house', 'Move sofa and cabinet to new house — Barangay Sicsican.', 500, 'Tomorrow', 'Purok 3', 'gcash', 'completed', 32, 450, '2026-10-22 19:50:32', '2026-10-23 19:50:32'),
(37, 11, 9, 'Wash and wax the family car', 'Wash and wax the family car — Barangay Sicsican.', 350, 'Today', 'Purok 4', 'maya', 'completed', 33, 350, '2026-10-23 19:50:32', '2026-10-24 19:50:32'),
(38, 18, 10, 'Motorcycle tune-up and chain adjust', 'Motorcycle tune-up and chain adjust — Barangay Sicsican.', 450, 'ASAP', 'Purok 5', 'cash', 'completed', 34, 450, '2026-10-24 19:50:32', '2026-10-25 19:50:32'),
(39, 25, 31, 'Print tarpaulin for the fiesta', 'Print tarpaulin for the fiesta — Barangay Sicsican.', 600, 'Flexible', 'Purok 1', 'gcash', 'completed', 31, 550, '2026-10-26 19:50:32', '2026-10-27 19:50:32'),
(40, 12, 29, 'Emcee for the barangay program', 'Emcee for the barangay program — Barangay Sicsican.', 1000, 'This week', 'Purok 2', 'maya', 'completed', 38, 1000, '2026-10-27 19:50:32', '2026-10-28 19:50:32'),
(41, 20, 30, 'Sound system for a wake', 'Sound system for a wake — Barangay Sicsican.', 800, 'Tomorrow', 'Purok 3', 'cash', 'completed', 43, 800, '2026-10-28 19:50:32', '2026-10-29 19:50:32'),
(42, 26, 32, 'Clean and feed the chicken coop', 'Clean and feed the chicken coop — Barangay Sicsican.', 250, 'Today', 'Purok 4', 'gcash', 'completed', 6, 200, '2026-10-29 19:50:32', '2026-10-30 19:50:32'),
(43, 13, 33, 'Half-day rice harvest help', 'Half-day rice harvest help — Barangay Sicsican.', 500, 'ASAP', 'Purok 5', 'maya', 'completed', 31, 500, '2026-10-30 19:50:32', '2026-10-31 19:50:32'),
(44, 20, 34, 'Check boat engine', 'Check boat engine — Barangay Sicsican.', 700, 'Flexible', 'Purok 1', 'cash', 'completed', 36, 700, '2026-11-01 19:50:32', '2026-11-02 19:50:32'),
(45, 27, 35, 'Tricycle trip to the hospital', 'Tricycle trip to the hospital — Barangay Sicsican.', 200, 'This week', 'Purok 2', 'gcash', 'completed', 43, 150, '2026-11-02 19:50:32', '2026-11-03 19:50:32'),
(46, 14, 36, 'Haul garden waste', 'Haul garden waste — Barangay Sicsican.', 300, 'Tomorrow', 'Purok 3', 'maya', 'completed', 6, 300, '2026-11-03 19:50:32', '2026-11-04 19:50:32'),
(47, 22, 37, 'Paint mural on the front wall', 'Paint mural on the front wall — Barangay Sicsican.', 1200, 'Today', 'Purok 4', 'cash', 'completed', 31, 1200, '2026-11-04 19:50:32', '2026-11-05 19:50:32'),
(48, 2, 38, 'Home massage (hilot)', 'Home massage (hilot) — Barangay Sicsican.', 400, 'ASAP', 'Purok 5', 'gcash', 'completed', 36, 350, '2026-11-05 19:50:32', '2026-11-06 19:50:32'),
(49, 15, 39, 'Family haircut at home', 'Family haircut at home — Barangay Sicsican.', 300, 'Flexible', 'Purok 1', 'maya', 'completed', 43, 300, '2026-11-07 19:50:32', '2026-11-08 19:50:32'),
(50, 22, 40, 'Fill in and translate documents', 'Fill in and translate documents — Barangay Sicsican.', 500, 'This week', 'Purok 2', 'cash', 'completed', 6, 500, '2026-11-08 19:50:32', '2026-11-09 19:50:32');

INSERT INTO `bids` (`bid_id`, `task_id`, `worker_id`, `amount`, `message`, `status`, `created_at`) VALUES
(1, 1, 3, 300, 'I can fix it today, tools ready.', 'pending', '2026-11-23 15:50:32'),
(2, 1, 5, 320, 'Available this afternoon.', 'pending', '2026-11-23 16:50:32'),
(3, 3, 4, 150, 'I pass by there every morning!', 'accepted', '2026-11-23 14:50:32'),
(4, 5, 5, 200, 'Can do it tomorrow morning.', 'accepted', '2026-11-21 19:50:32'),
(5, 8, 4, 200, 'I can go there now.', 'accepted', '2026-11-11 19:50:32'),
(6, 9, 6, 400, 'Done this many times, no problem.', 'pending', '2026-11-23 01:50:32'),
(7, 10, 3, 500, 'Includes chemical wash.', 'accepted', '2026-10-29 19:50:32'),
(8, 11, 8, 450, 'I bring my own cleaning supplies.', 'accepted', '2026-11-14 19:50:32'),
(9, 14, 3, 250, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-09-26 21:50:32'),
(10, 14, 30, 250, 'Pwede rin po ako.', 'rejected', '2026-09-26 22:50:32'),
(11, 15, 31, 250, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-09-27 21:50:32'),
(12, 15, 33, 300, 'Pwede rin po ako.', 'rejected', '2026-09-27 22:50:32'),
(13, 16, 38, 1200, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-09-28 21:50:32'),
(14, 16, 36, 1200, 'Pwede rin po ako.', 'rejected', '2026-09-28 22:50:32'),
(15, 17, 37, 1800, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-09-29 21:50:32'),
(16, 17, 41, 1800, 'Pwede rin po ako.', 'rejected', '2026-09-29 22:50:32'),
(17, 18, 35, 450, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-09-30 21:50:32'),
(18, 18, 45, 500, 'Pwede rin po ako.', 'rejected', '2026-09-30 22:50:32'),
(19, 19, 37, 1500, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-02 21:50:32'),
(20, 20, 36, 450, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-03 21:50:32'),
(21, 21, 43, 100, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-04 21:50:32'),
(22, 22, 41, 400, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-05 21:50:32'),
(23, 23, 42, 350, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-06 21:50:32'),
(24, 24, 29, 2450, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-08 21:50:32'),
(25, 25, 30, 700, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-09 21:50:32'),
(26, 26, 31, 120, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-10 21:50:32'),
(27, 27, 31, 50, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-11 21:50:32'),
(28, 28, 32, 400, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-12 21:50:32'),
(29, 29, 33, 600, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-14 21:50:32'),
(30, 30, 34, 1450, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-15 21:50:32'),
(31, 31, 31, 600, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-16 21:50:32'),
(32, 32, 36, 350, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-17 21:50:32'),
(33, 33, 28, 750, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-18 21:50:32'),
(34, 34, 29, 400, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-20 21:50:32'),
(35, 35, 31, 900, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-21 21:50:32'),
(36, 36, 32, 450, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-22 21:50:32'),
(37, 37, 33, 350, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-23 21:50:32'),
(38, 38, 34, 450, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-24 21:50:32'),
(39, 39, 31, 550, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-26 21:50:32'),
(40, 40, 38, 1000, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-27 21:50:32'),
(41, 41, 43, 800, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-28 21:50:32'),
(42, 42, 6, 200, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-29 21:50:32'),
(43, 43, 31, 500, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-10-30 21:50:32'),
(44, 44, 36, 700, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-11-01 21:50:32'),
(45, 45, 43, 150, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-11-02 21:50:32'),
(46, 46, 6, 300, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-11-03 21:50:32'),
(47, 47, 31, 1200, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-11-04 21:50:32'),
(48, 48, 36, 350, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-11-05 21:50:32'),
(49, 49, 43, 300, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-11-07 21:50:32'),
(50, 50, 6, 500, 'Kaya ko po ito, may sariling gamit.', 'accepted', '2026-11-08 21:50:32');

INSERT INTO `payments` (`payment_id`, `task_id`, `payer_id`, `payee_id`, `amount`, `method`, `reference_no`, `status`, `paid_at`) VALUES
(1, 8, 2, 4, 200, 'cash', NULL, 'paid', '2026-11-12 19:50:32'),
(2, 10, 2, 3, 500, 'gcash', '1009 482 771', 'paid', '2026-10-31 19:50:32'),
(3, 11, 9, 8, 450, 'cash', NULL, 'paid', '2026-11-15 19:50:32'),
(4, 14, 10, 3, 250, 'cash', NULL, 'paid', '2026-09-27 19:50:32'),
(5, 15, 17, 31, 250, 'gcash', 'GC-4100007919', 'paid', '2026-09-28 19:50:32'),
(6, 16, 24, 38, 1200, 'maya', 'MA-4100015838', 'paid', '2026-09-29 19:50:32'),
(7, 17, 11, 37, 1800, 'cash', NULL, 'paid', '2026-09-30 19:50:32'),
(8, 18, 18, 35, 450, 'gcash', 'GC-4100031676', 'paid', '2026-10-01 19:50:32'),
(9, 19, 25, 37, 1500, 'maya', 'MA-4100039595', 'paid', '2026-10-03 19:50:32'),
(10, 20, 12, 36, 450, 'cash', NULL, 'paid', '2026-10-04 19:50:32'),
(11, 21, 19, 43, 100, 'gcash', 'GC-4100055433', 'paid', '2026-10-05 19:50:32'),
(12, 22, 26, 41, 400, 'maya', 'MA-4100063352', 'paid', '2026-10-06 19:50:32'),
(13, 23, 13, 42, 350, 'cash', NULL, 'paid', '2026-10-07 19:50:32'),
(14, 24, 20, 29, 2450, 'gcash', 'GC-4100079190', 'paid', '2026-10-09 19:50:32'),
(15, 25, 27, 30, 700, 'maya', 'MA-4100087109', 'paid', '2026-10-10 19:50:32'),
(16, 26, 14, 31, 120, 'cash', NULL, 'paid', '2026-10-11 19:50:32'),
(17, 27, 21, 31, 50, 'gcash', 'GC-4100102947', 'paid', '2026-10-12 19:50:32'),
(18, 28, 2, 32, 400, 'maya', 'MA-4100110866', 'paid', '2026-10-13 19:50:32'),
(19, 29, 15, 33, 600, 'cash', NULL, 'paid', '2026-10-15 19:50:32'),
(20, 30, 22, 34, 1450, 'gcash', 'GC-4100126704', 'paid', '2026-10-16 19:50:32'),
(21, 31, 9, 31, 600, 'maya', 'MA-4100134623', 'paid', '2026-10-17 19:50:32'),
(22, 32, 16, 36, 350, 'cash', NULL, 'paid', '2026-10-18 19:50:32'),
(23, 33, 23, 28, 750, 'gcash', 'GC-4100150461', 'paid', '2026-10-19 19:50:32'),
(24, 34, 10, 29, 400, 'maya', 'MA-4100158380', 'paid', '2026-10-21 19:50:32'),
(25, 35, 18, 31, 900, 'cash', NULL, 'paid', '2026-10-22 19:50:32'),
(26, 36, 24, 32, 450, 'gcash', 'GC-4100174218', 'paid', '2026-10-23 19:50:32'),
(27, 37, 11, 33, 350, 'maya', 'MA-4100182137', 'paid', '2026-10-24 19:50:32'),
(28, 38, 18, 34, 450, 'cash', NULL, 'paid', '2026-10-25 19:50:32'),
(29, 39, 25, 31, 550, 'gcash', 'GC-4100197975', 'paid', '2026-10-27 19:50:32'),
(30, 40, 12, 38, 1000, 'maya', 'MA-4100205894', 'paid', '2026-10-28 19:50:32'),
(31, 41, 20, 43, 800, 'cash', NULL, 'paid', '2026-10-29 19:50:32'),
(32, 42, 26, 6, 200, 'gcash', 'GC-4100221732', 'paid', '2026-10-30 19:50:32'),
(33, 43, 13, 31, 500, 'maya', 'MA-4100229651', 'paid', '2026-10-31 19:50:32'),
(34, 44, 20, 36, 700, 'cash', NULL, 'paid', '2026-11-02 19:50:32'),
(35, 45, 27, 43, 150, 'gcash', 'GC-4100245489', 'paid', '2026-11-03 19:50:32'),
(36, 46, 14, 6, 300, 'maya', 'MA-4100253408', 'paid', '2026-11-04 19:50:32'),
(37, 47, 22, 31, 1200, 'cash', NULL, 'paid', '2026-11-05 19:50:32'),
(38, 48, 2, 36, 350, 'gcash', 'GC-4100269246', 'paid', '2026-11-06 19:50:32'),
(39, 49, 15, 43, 300, 'maya', 'MA-4100277165', 'paid', '2026-11-08 19:50:32'),
(40, 50, 22, 6, 500, 'cash', NULL, 'paid', '2026-11-09 19:50:32');

INSERT INTO `reviews` (`review_id`, `task_id`, `reviewer_id`, `reviewee_id`, `rating`, `comment`, `created_at`) VALUES
(1, 8, 2, 4, 5, 'Very fast and reliable! Highly recommended.', '2026-11-12 19:50:32'),
(2, 8, 4, 2, 5, 'Clear instructions and paid right away. Salamat po!', '2026-11-12 19:50:32'),
(3, 10, 2, 3, 4, 'Good work, aircon is cold again.', '2026-10-31 19:50:32'),
(4, 10, 3, 2, 5, 'Mabait na client, maayos kausap.', '2026-10-31 19:50:32'),
(5, 11, 9, 8, 5, 'Spotless! Will hire again.', '2026-11-15 19:50:32'),
(6, 14, 10, 3, 5, 'Napakabilis at maayos ang trabaho!', '2026-09-27 19:50:32'),
(7, 14, 3, 10, 4, 'Maayos kausap at nagbayad agad.', '2026-09-27 19:50:32'),
(8, 15, 17, 31, 5, 'Very reliable, will hire again.', '2026-09-28 19:50:32'),
(9, 15, 31, 17, 5, 'Maayos kausap at nagbayad agad.', '2026-09-28 19:50:32'),
(10, 16, 24, 38, 4, 'Good work, on time.', '2026-09-29 19:50:32'),
(11, 16, 38, 24, 5, 'Maayos kausap at nagbayad agad.', '2026-09-29 19:50:32'),
(12, 17, 11, 37, 5, 'Napakabilis at maayos ang trabaho!', '2026-09-30 19:50:32'),
(13, 17, 37, 11, 5, 'Maayos kausap at nagbayad agad.', '2026-09-30 19:50:32'),
(14, 18, 18, 35, 3, 'Okay lang, may kaunting pagkukulang.', '2026-10-01 19:50:32'),
(15, 18, 35, 18, 5, 'Maayos kausap at nagbayad agad.', '2026-10-01 19:50:32'),
(16, 19, 25, 37, 5, 'Sulit ang bayad, salamat po!', '2026-10-03 19:50:32'),
(17, 19, 37, 25, 5, 'Maayos kausap at nagbayad agad.', '2026-10-03 19:50:32'),
(18, 20, 12, 36, 4, 'Good work, on time.', '2026-10-04 19:50:32'),
(19, 20, 36, 12, 5, 'Maayos kausap at nagbayad agad.', '2026-10-04 19:50:32'),
(20, 21, 19, 43, 5, 'Very reliable, will hire again.', '2026-10-05 19:50:32'),
(21, 21, 43, 19, 4, 'Maayos kausap at nagbayad agad.', '2026-10-05 19:50:32'),
(22, 22, 26, 41, 5, 'Sulit ang bayad, salamat po!', '2026-10-06 19:50:32'),
(23, 22, 41, 26, 5, 'Maayos kausap at nagbayad agad.', '2026-10-06 19:50:32'),
(24, 23, 13, 42, 4, 'Maayos naman, konting bagal lang.', '2026-10-07 19:50:32'),
(25, 23, 42, 13, 5, 'Maayos kausap at nagbayad agad.', '2026-10-07 19:50:32'),
(26, 24, 20, 29, 2, 'Late dumating.', '2026-10-09 19:50:32'),
(27, 24, 29, 20, 5, 'Maayos kausap at nagbayad agad.', '2026-10-09 19:50:32'),
(28, 25, 27, 30, 5, 'Sulit ang bayad, salamat po!', '2026-10-10 19:50:32'),
(29, 25, 30, 27, 5, 'Maayos kausap at nagbayad agad.', '2026-10-10 19:50:32'),
(30, 26, 14, 31, 4, 'Good work, on time.', '2026-10-11 19:50:32'),
(31, 26, 31, 14, 5, 'Maayos kausap at nagbayad agad.', '2026-10-11 19:50:32'),
(32, 27, 21, 31, 5, 'Very reliable, will hire again.', '2026-10-12 19:50:32'),
(33, 27, 31, 21, 5, 'Maayos kausap at nagbayad agad.', '2026-10-12 19:50:32'),
(34, 28, 2, 32, 5, 'Sulit ang bayad, salamat po!', '2026-10-13 19:50:32'),
(35, 28, 32, 2, 4, 'Maayos kausap at nagbayad agad.', '2026-10-13 19:50:32'),
(36, 29, 15, 33, 3, 'Okay lang, may kaunting pagkukulang.', '2026-10-15 19:50:32'),
(37, 29, 33, 15, 5, 'Maayos kausap at nagbayad agad.', '2026-10-15 19:50:32'),
(38, 30, 22, 34, 5, 'Very reliable, will hire again.', '2026-10-16 19:50:32'),
(39, 30, 34, 22, 5, 'Maayos kausap at nagbayad agad.', '2026-10-16 19:50:32'),
(40, 31, 9, 31, 4, 'Maayos naman, konting bagal lang.', '2026-10-17 19:50:32'),
(41, 31, 31, 9, 5, 'Maayos kausap at nagbayad agad.', '2026-10-17 19:50:32'),
(42, 32, 16, 36, 5, 'Napakabilis at maayos ang trabaho!', '2026-10-18 19:50:32'),
(43, 32, 36, 16, 5, 'Maayos kausap at nagbayad agad.', '2026-10-18 19:50:32'),
(44, 33, 23, 28, 5, 'Very reliable, will hire again.', '2026-10-19 19:50:32'),
(45, 33, 28, 23, 5, 'Maayos kausap at nagbayad agad.', '2026-10-19 19:50:32');

INSERT INTO `conversations` (`conversation_id`, `client_id`, `worker_id`, `task_id`, `created_at`) VALUES
(1, 2, 3, 1, '2026-11-23 15:50:32'),
(2, 2, 4, 3, '2026-11-23 14:50:32'),
(3, 11, 5, 5, '2026-11-21 19:50:32'),
(4, 9, 6, 9, '2026-11-23 16:50:32'),
(5, 2, 5, 1, '2026-11-23 16:50:32'),
(6, 9, 8, 11, '2026-11-23 16:50:32'),
(7, 10, 3, 14, '2026-09-26 23:50:32'),
(8, 17, 31, 15, '2026-09-27 23:50:32'),
(9, 24, 38, 16, '2026-09-28 23:50:32'),
(10, 11, 37, 17, '2026-09-29 23:50:32'),
(11, 18, 35, 18, '2026-09-30 23:50:32'),
(12, 25, 37, 19, '2026-10-02 23:50:32'),
(13, 12, 36, 20, '2026-10-03 23:50:32'),
(14, 19, 43, 21, '2026-10-04 23:50:32'),
(15, 26, 41, 22, '2026-10-05 23:50:32'),
(16, 13, 42, 23, '2026-10-06 23:50:32'),
(17, 20, 29, 24, '2026-10-08 23:50:32'),
(18, 27, 30, 25, '2026-10-09 23:50:32'),
(19, 14, 31, 26, '2026-10-10 23:50:32'),
(20, 21, 31, 27, '2026-10-11 23:50:32'),
(21, 2, 32, 28, '2026-10-12 23:50:32'),
(22, 15, 33, 29, '2026-10-14 23:50:32'),
(23, 22, 34, 30, '2026-10-15 23:50:32'),
(24, 9, 31, 31, '2026-10-16 23:50:32'),
(25, 16, 36, 32, '2026-10-17 23:50:32'),
(26, 23, 28, 33, '2026-10-18 23:50:32'),
(27, 10, 29, 34, '2026-10-20 23:50:32'),
(28, 18, 31, 35, '2026-10-21 23:50:32'),
(29, 24, 32, 36, '2026-10-22 23:50:32'),
(30, 11, 33, 37, '2026-10-23 23:50:32'),
(31, 18, 34, 38, '2026-10-24 23:50:32'),
(32, 25, 31, 39, '2026-10-26 23:50:32'),
(33, 12, 38, 40, '2026-10-27 23:50:32'),
(34, 20, 43, 41, '2026-10-28 23:50:32'),
(35, 26, 6, 42, '2026-10-29 23:50:32'),
(36, 13, 31, 43, '2026-10-30 23:50:32'),
(37, 20, 36, 44, '2026-11-01 23:50:32'),
(38, 27, 43, 45, '2026-11-02 23:50:32'),
(39, 14, 6, 46, '2026-11-03 23:50:32'),
(40, 22, 31, 47, '2026-11-04 23:50:32'),
(41, 2, 36, 48, '2026-11-05 23:50:32'),
(42, 15, 43, 49, '2026-11-07 23:50:32'),
(43, 22, 6, 50, '2026-11-08 23:50:32');

INSERT INTO `messages` (`message_id`, `conversation_id`, `sender_id`, `body`, `is_read`, `sent_at`) VALUES
(1, 1, 3, 'Good morning! Kaya ko ma-ayos ang faucet ngayong araw.', 1, '2026-11-23 15:50:32'),
(2, 1, 2, 'Sige! Anong oras ka available?', 1, '2026-11-23 15:55:32'),
(3, 1, 3, 'Around 2PM po. Sasabihin ko na lang kung malapit na ako.', 0, '2026-11-23 16:00:32'),
(4, 2, 4, 'Andito na ako sa Robinsons. Send na po ng list.', 1, '2026-11-23 18:20:32'),
(5, 2, 2, 'Rice 5kg, eggs 1 tray, cooking oil 1L, at 2 can sardinas. Salamat!', 1, '2026-11-23 18:22:32'),
(6, 2, 4, 'Nakita ko na. 30 mins lang babalik na ako.', 0, '2026-11-23 18:25:32'),
(7, 3, 11, 'Pedro, pwede ka bukas ng umaga?', 1, '2026-11-21 19:50:32'),
(8, 3, 5, 'Opo, 8AM nandyan na ako.', 1, '2026-11-21 19:50:32'),
(9, 4, 9, 'Sir Rolly, pwede po ba bukas ng hapon?', 1, '2026-11-23 17:00:32'),
(10, 5, 2, 'Pedro, salamat sa bid. Titingnan ko muna ang ibang offer.', 1, '2026-11-23 17:00:32'),
(11, 6, 9, 'Ana, maraming salamat sa linis! Babalikan ka namin.', 1, '2026-11-23 17:00:32'),
(12, 7, 10, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 1.', 1, '2026-09-27 00:50:32'),
(13, 8, 17, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 2.', 1, '2026-09-28 00:50:32'),
(14, 9, 24, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 3.', 1, '2026-09-29 00:50:32'),
(15, 10, 11, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 4.', 1, '2026-09-30 00:50:32'),
(16, 11, 18, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 5.', 1, '2026-10-01 00:50:32'),
(17, 12, 25, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 1.', 1, '2026-10-03 00:50:32'),
(18, 13, 12, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 2.', 1, '2026-10-04 00:50:32'),
(19, 14, 19, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 3.', 1, '2026-10-05 00:50:32'),
(20, 15, 26, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 4.', 1, '2026-10-06 00:50:32'),
(21, 16, 13, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 5.', 1, '2026-10-07 00:50:32'),
(22, 17, 20, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 1.', 1, '2026-10-09 00:50:32'),
(23, 18, 27, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 2.', 1, '2026-10-10 00:50:32'),
(24, 19, 14, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 3.', 1, '2026-10-11 00:50:32'),
(25, 20, 21, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 4.', 1, '2026-10-12 00:50:32'),
(26, 21, 2, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 5.', 1, '2026-10-13 00:50:32'),
(27, 22, 15, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 1.', 1, '2026-10-15 00:50:32'),
(28, 23, 22, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 2.', 1, '2026-10-16 00:50:32'),
(29, 24, 9, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 3.', 1, '2026-10-17 00:50:32'),
(30, 25, 16, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 4.', 1, '2026-10-18 00:50:32'),
(31, 26, 23, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 5.', 1, '2026-10-19 00:50:32'),
(32, 27, 10, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 1.', 1, '2026-10-21 00:50:32'),
(33, 28, 18, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 2.', 1, '2026-10-22 00:50:32'),
(34, 29, 24, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 3.', 1, '2026-10-23 00:50:32'),
(35, 30, 11, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 4.', 1, '2026-10-24 00:50:32'),
(36, 31, 18, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 5.', 1, '2026-10-25 00:50:32'),
(37, 32, 25, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 1.', 1, '2026-10-27 00:50:32'),
(38, 33, 12, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 2.', 1, '2026-10-28 00:50:32'),
(39, 34, 20, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 3.', 1, '2026-10-29 00:50:32'),
(40, 35, 26, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 4.', 1, '2026-10-30 00:50:32'),
(41, 36, 13, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 5.', 1, '2026-10-31 00:50:32'),
(42, 37, 20, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 1.', 1, '2026-11-02 00:50:32'),
(43, 38, 27, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 2.', 1, '2026-11-03 00:50:32'),
(44, 39, 14, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 3.', 1, '2026-11-04 00:50:32'),
(45, 40, 22, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 4.', 1, '2026-11-05 00:50:32'),
(46, 41, 2, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 5.', 1, '2026-11-06 00:50:32'),
(47, 42, 15, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 1.', 1, '2026-11-08 00:50:32'),
(48, 43, 22, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok 2.', 1, '2026-11-09 00:50:32');

INSERT INTO `notifications` (`notification_id`, `user_id`, `task_id`, `type`, `message`, `is_read`, `created_at`) VALUES
(1, 2, 1, 'bid', 'Juan Dela Cruz bid ₱300 on "Fix leaking kitchen faucet"', 0, '2026-11-23 15:50:32'),
(2, 2, 1, 'bid', 'Pedro Santos bid ₱320 on "Fix leaking kitchen faucet"', 0, '2026-11-23 16:50:32'),
(3, 4, 3, 'bid_accepted', 'Your ₱150 bid on "Grocery run — Robinsons Place Palawan" was accepted', 1, '2026-11-23 14:50:32'),
(4, 9, 9, 'bid', 'Rolly Manalo bid ₱400 on "Install ceiling fan in bedroom"', 0, '2026-11-23 01:50:32'),
(5, 1, NULL, 'verification', 'Bong Torres submitted a Barangay Clearance for verification', 0, '2026-11-22 19:50:32'),
(6, 3, 14, 'completed', '"Unclog bathroom sink" was marked complete — ₱250 paid via CASH', 1, '2026-09-27 19:50:32'),
(7, 31, 15, 'completed', '"Replace broken outlet and breaker" was marked complete — ₱250 paid via GCASH', 1, '2026-09-28 19:50:32'),
(8, 38, 16, 'completed', '"Repair leaking roof near the kitchen" was marked complete — ₱1,200 paid via MAYA', 1, '2026-09-29 19:50:32'),
(9, 37, 17, 'completed', '"Install 4 CCTV cameras" was marked complete — ₱1,800 paid via CASH', 1, '2026-09-30 19:50:32'),
(10, 35, 18, 'completed', '"Weld loose gate hinge" was marked complete — ₱450 paid via GCASH', 1, '2026-10-01 19:50:32'),
(11, 37, 19, 'completed', '"Tile bathroom floor (3 sqm)" was marked complete — ₱1,500 paid via MAYA', 1, '2026-10-03 19:50:32'),
(12, 36, 20, 'completed', '"Replace cracked window glass" was marked complete — ₱450 paid via CASH', 1, '2026-10-04 19:50:32'),
(13, 43, 21, 'completed', '"Duplicate house keys and fix door lock" was marked complete — ₱100 paid via GCASH', 1, '2026-10-05 19:50:32'),
(14, 41, 22, 'completed', '"Assemble two-door wardrobe" was marked complete — ₱400 paid via MAYA', 1, '2026-10-06 19:50:32'),
(15, 42, 23, 'completed', '"Hem curtains and school uniforms" was marked complete — ₱350 paid via CASH', 1, '2026-10-07 19:50:32'),
(16, 29, 24, 'completed', '"Catering for 30 guests (birthday)" was marked complete — ₱2,450 paid via GCASH', 1, '2026-10-09 19:50:32'),
(17, 30, 25, 'completed', '"Bake a birthday cake" was marked complete — ₱700 paid via MAYA', 1, '2026-10-10 19:50:32'),
(18, 31, 26, 'completed', '"Refill and deliver 5 water containers" was marked complete — ₱120 paid via CASH', 1, '2026-10-11 19:50:32'),
(19, 31, 27, 'completed', '"Deliver an LPG tank" was marked complete — ₱50 paid via GCASH', 1, '2026-10-12 19:50:32'),
(20, 32, 28, 'completed', '"Babysit two kids (evening)" was marked complete — ₱400 paid via MAYA', 1, '2026-10-13 19:50:32'),
(21, 33, 29, 'completed', '"Companion for my lola for a day" was marked complete — ₱600 paid via CASH', 1, '2026-10-15 19:50:32'),
(22, 34, 30, 'completed', '"Photographer for a baptism" was marked complete — ₱1,450 paid via GCASH', 1, '2026-10-16 19:50:32'),
(23, 31, 31, 'completed', '"Tutor Grade 6 math (4 sessions)" was marked complete — ₱600 paid via MAYA', 1, '2026-10-17 19:50:32'),
(24, 36, 32, 'completed', '"Set up home Wi-Fi router" was marked complete — ₱350 paid via CASH', 1, '2026-10-18 19:50:32'),
(25, 28, 33, 'completed', '"Pest control for the kitchen" was marked complete — ₱750 paid via GCASH', 1, '2026-10-19 19:50:32'),
(26, 29, 34, 'completed', '"Groom two dogs" was marked complete — ₱400 paid via MAYA', 1, '2026-10-21 19:50:32'),
(27, 31, 35, 'completed', '"Landscape the front garden" was marked complete — ₱900 paid via CASH', 1, '2026-10-22 19:50:32'),
(28, 32, 36, 'completed', '"Move sofa and cabinet to new house" was marked complete — ₱450 paid via GCASH', 1, '2026-10-23 19:50:32'),
(29, 33, 37, 'completed', '"Wash and wax the family car" was marked complete — ₱350 paid via MAYA', 1, '2026-10-24 19:50:32'),
(30, 34, 38, 'completed', '"Motorcycle tune-up and chain adjust" was marked complete — ₱450 paid via CASH', 1, '2026-10-25 19:50:32'),
(31, 31, 39, 'completed', '"Print tarpaulin for the fiesta" was marked complete — ₱550 paid via GCASH', 1, '2026-10-27 19:50:32'),
(32, 38, 40, 'completed', '"Emcee for the barangay program" was marked complete — ₱1,000 paid via MAYA', 1, '2026-10-28 19:50:32'),
(33, 43, 41, 'completed', '"Sound system for a wake" was marked complete — ₱800 paid via CASH', 1, '2026-10-29 19:50:32'),
(34, 6, 42, 'completed', '"Clean and feed the chicken coop" was marked complete — ₱200 paid via GCASH', 1, '2026-10-30 19:50:32'),
(35, 31, 43, 'completed', '"Half-day rice harvest help" was marked complete — ₱500 paid via MAYA', 1, '2026-10-31 19:50:32'),
(36, 36, 44, 'completed', '"Check boat engine" was marked complete — ₱700 paid via CASH', 1, '2026-11-02 19:50:32'),
(37, 43, 45, 'completed', '"Tricycle trip to the hospital" was marked complete — ₱150 paid via GCASH', 1, '2026-11-03 19:50:32'),
(38, 6, 46, 'completed', '"Haul garden waste" was marked complete — ₱300 paid via MAYA', 1, '2026-11-04 19:50:32'),
(39, 31, 47, 'completed', '"Paint mural on the front wall" was marked complete — ₱1,200 paid via CASH', 1, '2026-11-05 19:50:32'),
(40, 36, 48, 'completed', '"Home massage (hilot)" was marked complete — ₱350 paid via GCASH', 1, '2026-11-06 19:50:32'),
(41, 43, 49, 'completed', '"Family haircut at home" was marked complete — ₱300 paid via MAYA', 1, '2026-11-08 19:50:32'),
(42, 6, 50, 'completed', '"Fill in and translate documents" was marked complete — ₱500 paid via CASH', 1, '2026-11-09 19:50:32');

-- Business rules enforced by the database (triggers)
DELIMITER $$
CREATE TRIGGER trg_users_bu BEFORE UPDATE ON users FOR EACH ROW
BEGIN
  IF (NEW.role <> OLD.role) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: A user role cannot be changed after registration.';
  END IF;
END $$

CREATE TRIGGER trg_verifications_bi BEFORE INSERT ON verifications FOR EACH ROW
BEGIN
  IF (NOT EXISTS (SELECT 1 FROM users u WHERE u.user_id = NEW.user_id AND u.role = 'worker')) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: Only worker accounts can submit a Barangay verification.';
  END IF;
  IF (NEW.reviewed_by IS NOT NULL AND NOT EXISTS (SELECT 1 FROM users u WHERE u.user_id = NEW.reviewed_by AND u.role = 'admin')) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: Only a barangay admin can review a verification.';
  END IF;
END $$

CREATE TRIGGER trg_verifications_bu BEFORE UPDATE ON verifications FOR EACH ROW
BEGIN
  IF (NEW.reviewed_by IS NOT NULL AND NOT EXISTS (SELECT 1 FROM users u WHERE u.user_id = NEW.reviewed_by AND u.role = 'admin')) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: Only a barangay admin can review a verification.';
  END IF;
END $$

CREATE TRIGGER trg_tasks_bi BEFORE INSERT ON tasks FOR EACH ROW
BEGIN
  IF (NOT EXISTS (SELECT 1 FROM users u WHERE u.user_id = NEW.client_id AND u.role = 'client' AND u.is_active = 1)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: Only active client accounts can post tasks.';
  END IF;
END $$

CREATE TRIGGER trg_tasks_bu BEFORE UPDATE ON tasks FOR EACH ROW
BEGIN
  IF (OLD.status IN ('completed','cancelled') AND NEW.status <> OLD.status) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: A completed or cancelled task cannot change status.';
  END IF;
  IF (NEW.status = 'completed' AND OLD.status NOT IN ('in_progress','completed')) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: Only a task that is in progress can be completed.';
  END IF;
  IF (NEW.status IN ('in_progress','completed') AND (NEW.assigned_worker_id IS NULL OR NEW.agreed_price IS NULL)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: A hired task needs an assigned worker and an agreed price.';
  END IF;
  IF (OLD.agreed_price IS NOT NULL AND (NEW.agreed_price IS NULL OR NEW.agreed_price <> OLD.agreed_price)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: The agreed price is locked once a worker is hired.';
  END IF;
  IF (OLD.assigned_worker_id IS NOT NULL AND NEW.assigned_worker_id IS NOT NULL AND NEW.assigned_worker_id <> OLD.assigned_worker_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: The hired worker cannot be changed once assigned.';
  END IF;
  IF (NEW.status = 'in_progress' AND OLD.status <> 'in_progress' AND NOT EXISTS (SELECT 1 FROM bids b WHERE b.task_id = NEW.task_id AND b.worker_id = NEW.assigned_worker_id AND b.status = 'accepted' AND b.amount = NEW.agreed_price)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: A task can only be hired out through an accepted bid at the agreed price.';
  END IF;
END $$

CREATE TRIGGER trg_bids_bi BEFORE INSERT ON bids FOR EACH ROW
BEGIN
  IF (NOT EXISTS (SELECT 1 FROM users u WHERE u.user_id = NEW.worker_id AND u.role = 'worker' AND u.is_active = 1)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: Only active worker accounts can place bids.';
  END IF;
  IF (NOT EXISTS (SELECT 1 FROM verifications v WHERE v.user_id = NEW.worker_id AND v.status = 'approved')) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: Only Barangay-verified workers can bid.';
  END IF;
  IF (NOT EXISTS (SELECT 1 FROM tasks t WHERE t.task_id = NEW.task_id AND t.status IN ('open','bidding'))) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: Bids can only be placed on open tasks.';
  END IF;
END $$

CREATE TRIGGER trg_payments_bi BEFORE INSERT ON payments FOR EACH ROW
BEGIN
  IF (NOT EXISTS (SELECT 1 FROM tasks t WHERE t.task_id = NEW.task_id AND t.status = 'completed' AND t.client_id = NEW.payer_id AND t.assigned_worker_id = NEW.payee_id AND t.agreed_price = NEW.amount)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: A payment must be from the client to the hired worker for the agreed price of a completed task.';
  END IF;
END $$

CREATE TRIGGER trg_reviews_bi BEFORE INSERT ON reviews FOR EACH ROW
BEGIN
  IF (NEW.reviewer_id = NEW.reviewee_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: You cannot review yourself.';
  END IF;
  IF (NOT EXISTS (SELECT 1 FROM tasks t WHERE t.task_id = NEW.task_id AND t.status = 'completed' AND ((t.client_id = NEW.reviewer_id AND t.assigned_worker_id = NEW.reviewee_id) OR (t.client_id = NEW.reviewee_id AND t.assigned_worker_id = NEW.reviewer_id)))) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: Only the client and the hired worker of a completed task can review each other.';
  END IF;
END $$

CREATE TRIGGER trg_conversations_bi BEFORE INSERT ON conversations FOR EACH ROW
BEGIN
  IF (NEW.client_id = NEW.worker_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: A conversation needs two different people.';
  END IF;
END $$

CREATE TRIGGER trg_messages_bi BEFORE INSERT ON messages FOR EACH ROW
BEGIN
  IF (NOT EXISTS (SELECT 1 FROM conversations c WHERE c.conversation_id = NEW.conversation_id AND (NEW.sender_id = c.client_id OR NEW.sender_id = c.worker_id))) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'TaskKo rule: Only the two people in a conversation can send messages in it.';
  END IF;
END $$

DELIMITER ;
