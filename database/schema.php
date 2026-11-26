<?php
declare(strict_types=1);

/**
 * TaskKo database schema (12 tables, 3 views, 10 triggers). One definition, rendered for MySQL or SQLite.
 *
 * Business rules live IN THE DATABASE (not only in api.php):
 *   - declarative: PRIMARY/FOREIGN/UNIQUE keys, ENUM / CHECK constraints, NOT NULL, ON DELETE rules
 *   - procedural : BEFORE INSERT / BEFORE UPDATE triggers (see taskko_rules() below)
 * See docs/BUSINESS_RULES.md for the full list.
 */
function taskko_schema(string $driver): array
{
    return array_merge(taskko_tables($driver), taskko_views($driver), taskko_triggers($driver));
}

function taskko_tables(string $driver): array
{
    $my = $driver === 'mysql';
    $pk   = $my ? 'INT UNSIGNED AUTO_INCREMENT PRIMARY KEY' : 'INTEGER PRIMARY KEY AUTOINCREMENT';
    $id   = $my ? 'INT UNSIGNED' : 'INTEGER';
    $bool = $my ? 'TINYINT(1)' : 'INTEGER';
    $end  = $my ? ' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci' : '';
    $enum = function (string $col, array $values) use ($my): string {
        $list = "'" . implode("','", $values) . "'";
        return $my ? "ENUM($list)" : "TEXT CHECK ($col IN ($list))";
    };

    return [
        // ── People ──────────────────────────────────────────────
        "CREATE TABLE users (
            user_id        $pk,
            first_name     VARCHAR(50)  NOT NULL,
            last_name      VARCHAR(50)  NOT NULL,
            email          VARCHAR(120) NOT NULL UNIQUE,
            password_hash  VARCHAR(255) NOT NULL,
            role           {$enum('role', ['client', 'worker', 'admin'])} NOT NULL DEFAULT 'client',
            phone          VARCHAR(20),
            purok          VARCHAR(60),
            about          TEXT,
            is_active      $bool NOT NULL DEFAULT 1,
            created_at     DATETIME NOT NULL,
            CONSTRAINT chk_users_email  CHECK (email LIKE '%_@_%._%'),
            CONSTRAINT chk_users_active CHECK (is_active IN (0, 1))
        )$end",

        "CREATE TABLE verifications (
            verification_id $pk,
            user_id         $id NOT NULL,
            id_type         VARCHAR(60) NOT NULL,
            id_number       VARCHAR(60),
            clearance_no    VARCHAR(60) NOT NULL,
            status          {$enum('status', ['pending', 'approved', 'rejected'])} NOT NULL DEFAULT 'pending',
            remarks         VARCHAR(255),
            reviewed_by     $id NULL,
            submitted_at    DATETIME NOT NULL,
            reviewed_at     DATETIME NULL,
            FOREIGN KEY (user_id)     REFERENCES users(user_id) ON DELETE CASCADE,
            FOREIGN KEY (reviewed_by) REFERENCES users(user_id) ON DELETE SET NULL
        )$end",

        // ── Catalog ─────────────────────────────────────────────
        "CREATE TABLE categories (
            category_id $pk,
            name        VARCHAR(80) NOT NULL UNIQUE,
            description VARCHAR(255)
        )$end",

        "CREATE TABLE skills (
            skill_id    $pk,
            category_id $id NOT NULL,
            name        VARCHAR(60) NOT NULL UNIQUE,
            FOREIGN KEY (category_id) REFERENCES categories(category_id) ON DELETE CASCADE
        )$end",

        "CREATE TABLE worker_skills (
            user_id  $id NOT NULL,
            skill_id $id NOT NULL,
            PRIMARY KEY (user_id, skill_id),
            FOREIGN KEY (user_id)  REFERENCES users(user_id)   ON DELETE CASCADE,
            FOREIGN KEY (skill_id) REFERENCES skills(skill_id) ON DELETE CASCADE
        )$end",

        // ── Work ────────────────────────────────────────────────
        "CREATE TABLE tasks (
            task_id            $pk,
            client_id          $id NOT NULL,
            category_id        $id NOT NULL,
            title              VARCHAR(120) NOT NULL,
            description        TEXT,
            budget             DECIMAL(10,2) NOT NULL,
            urgency            {$enum('urgency', ['Flexible', 'This week', 'Tomorrow', 'Today', 'ASAP'])} NOT NULL DEFAULT 'Flexible',
            location           VARCHAR(100),
            payment_method     {$enum('payment_method', ['cash', 'gcash', 'maya'])} NOT NULL DEFAULT 'cash',
            status             {$enum('status', ['open', 'bidding', 'in_progress', 'completed', 'cancelled'])} NOT NULL DEFAULT 'open',
            assigned_worker_id $id NULL,
            agreed_price       DECIMAL(10,2) NULL,
            created_at         DATETIME NOT NULL,
            completed_at       DATETIME NULL,
            CONSTRAINT chk_tasks_budget CHECK (budget > 0),
            CONSTRAINT chk_tasks_price  CHECK (agreed_price IS NULL OR agreed_price > 0),
            FOREIGN KEY (client_id)          REFERENCES users(user_id) ON DELETE CASCADE,
            FOREIGN KEY (category_id)        REFERENCES categories(category_id),
            FOREIGN KEY (assigned_worker_id) REFERENCES users(user_id) ON DELETE SET NULL
        )$end",

        "CREATE TABLE bids (
            bid_id     $pk,
            task_id    $id NOT NULL,
            worker_id  $id NOT NULL,
            amount     DECIMAL(10,2) NOT NULL,
            message    VARCHAR(255),
            status     {$enum('status', ['pending', 'accepted', 'rejected', 'withdrawn'])} NOT NULL DEFAULT 'pending',
            created_at DATETIME NOT NULL,
            UNIQUE (task_id, worker_id),
            CONSTRAINT chk_bids_amount CHECK (amount > 0),
            FOREIGN KEY (task_id)   REFERENCES tasks(task_id) ON DELETE CASCADE,
            FOREIGN KEY (worker_id) REFERENCES users(user_id) ON DELETE CASCADE
        )$end",

        "CREATE TABLE payments (
            payment_id   $pk,
            task_id      $id NOT NULL UNIQUE,
            payer_id     $id NOT NULL,
            payee_id     $id NOT NULL,
            amount       DECIMAL(10,2) NOT NULL,
            method       {$enum('method', ['cash', 'gcash', 'maya'])} NOT NULL,
            reference_no VARCHAR(60),
            status       {$enum('status', ['pending', 'paid'])} NOT NULL DEFAULT 'paid',
            paid_at      DATETIME NOT NULL,
            CONSTRAINT chk_payments_amount CHECK (amount > 0),
            CONSTRAINT chk_payments_ref    CHECK (method = 'cash' OR (reference_no IS NOT NULL AND reference_no <> '')),
            FOREIGN KEY (task_id)  REFERENCES tasks(task_id) ON DELETE CASCADE,
            FOREIGN KEY (payer_id) REFERENCES users(user_id) ON DELETE CASCADE,
            FOREIGN KEY (payee_id) REFERENCES users(user_id) ON DELETE CASCADE
        )$end",

        "CREATE TABLE reviews (
            review_id   $pk,
            task_id     $id NOT NULL,
            reviewer_id $id NOT NULL,
            reviewee_id $id NOT NULL,
            rating      TINYINT NOT NULL,
            comment     TEXT,
            created_at  DATETIME NOT NULL,
            UNIQUE (task_id, reviewer_id),
            CONSTRAINT chk_reviews_rating CHECK (rating BETWEEN 1 AND 5),
            FOREIGN KEY (task_id)     REFERENCES tasks(task_id) ON DELETE CASCADE,
            FOREIGN KEY (reviewer_id) REFERENCES users(user_id) ON DELETE CASCADE,
            FOREIGN KEY (reviewee_id) REFERENCES users(user_id) ON DELETE CASCADE
        )$end",

        // ── Communication ───────────────────────────────────────
        "CREATE TABLE conversations (
            conversation_id $pk,
            client_id       $id NOT NULL,
            worker_id       $id NOT NULL,
            task_id         $id NULL,
            created_at      DATETIME NOT NULL,
            UNIQUE (client_id, worker_id),
            FOREIGN KEY (client_id) REFERENCES users(user_id) ON DELETE CASCADE,
            FOREIGN KEY (worker_id) REFERENCES users(user_id) ON DELETE CASCADE,
            FOREIGN KEY (task_id)   REFERENCES tasks(task_id) ON DELETE SET NULL
        )$end",

        "CREATE TABLE messages (
            message_id      $pk,
            conversation_id $id NOT NULL,
            sender_id       $id NOT NULL,
            body            TEXT NOT NULL,
            is_read         $bool NOT NULL DEFAULT 0,
            sent_at         DATETIME NOT NULL,
            CONSTRAINT chk_messages_body CHECK (LENGTH(TRIM(body)) > 0),
            FOREIGN KEY (conversation_id) REFERENCES conversations(conversation_id) ON DELETE CASCADE,
            FOREIGN KEY (sender_id)       REFERENCES users(user_id) ON DELETE CASCADE
        )$end",

        "CREATE TABLE notifications (
            notification_id $pk,
            user_id         $id NOT NULL,
            task_id         $id NULL,
            type            VARCHAR(30) NOT NULL,
            message         VARCHAR(255) NOT NULL,
            is_read         $bool NOT NULL DEFAULT 0,
            created_at      DATETIME NOT NULL,
            FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
            FOREIGN KEY (task_id) REFERENCES tasks(task_id) ON DELETE CASCADE
        )$end",

        // ── Indexes for the most common lookups ─────────────────
        "CREATE INDEX idx_tasks_status   ON tasks(status)",
        "CREATE INDEX idx_tasks_category ON tasks(category_id)",
        "CREATE INDEX idx_bids_worker    ON bids(worker_id)",
        "CREATE INDEX idx_msg_conv       ON messages(conversation_id)",
        "CREATE INDEX idx_notif_user     ON notifications(user_id, is_read)",
        "CREATE INDEX idx_reviews_target ON reviews(reviewee_id)",
    ];
}

/** Views: reusable read models used by the app's reports and by database/queries.sql. */
function taskko_views(string $driver): array
{
    $my  = $driver === 'mysql';
    $cat = fn(string $a, string $b) => $my ? "CONCAT($a, ' ', $b)" : "$a || ' ' || $b";

    return [
        // Every task with its client, category, hired worker and number of bids.
        "CREATE VIEW v_task_overview AS
         SELECT t.task_id, t.title, c.name AS category,
                {$cat('cl.first_name', 'cl.last_name')} AS client,
                {$cat('w.first_name', 'w.last_name')}  AS worker,
                t.budget, t.agreed_price, t.status, t.created_at,
                (SELECT COUNT(*) FROM bids b WHERE b.task_id = t.task_id) AS bid_count
         FROM tasks t
         JOIN categories c  ON c.category_id = t.category_id
         JOIN users cl      ON cl.user_id    = t.client_id
         LEFT JOIN users w  ON w.user_id     = t.assigned_worker_id",

        // Worker scoreboard: jobs finished, money earned, average star rating.
        "CREATE VIEW v_worker_leaderboard AS
         SELECT u.user_id AS worker_id, {$cat('u.first_name', 'u.last_name')} AS worker, u.purok,
                (SELECT COUNT(*) FROM tasks t WHERE t.assigned_worker_id = u.user_id AND t.status = 'completed') AS jobs_completed,
                (SELECT COALESCE(SUM(p.amount), 0) FROM payments p WHERE p.payee_id = u.user_id)                  AS total_earned,
                (SELECT ROUND(AVG(r.rating), 2) FROM reviews r WHERE r.reviewee_id = u.user_id)                   AS avg_rating,
                (SELECT COUNT(*) FROM reviews r WHERE r.reviewee_id = u.user_id)                                  AS review_count
         FROM users u
         WHERE u.role = 'worker'",

        // Demand per category (uses GROUP BY).
        "CREATE VIEW v_category_stats AS
         SELECT c.category_id, c.name AS category, COUNT(t.task_id) AS total_tasks,
                SUM(CASE WHEN t.status = 'completed' THEN 1 ELSE 0 END) AS completed_tasks,
                ROUND(AVG(t.budget), 2) AS avg_budget
         FROM categories c
         LEFT JOIN tasks t ON t.category_id = c.category_id
         GROUP BY c.category_id, c.name",
    ];
}

/**
 * Business rules enforced by the database engine itself.
 * Each rule: [table, event, condition that means "VIOLATION", message].
 * Rendered as BEFORE INSERT / BEFORE UPDATE triggers (MySQL: SIGNAL, SQLite: RAISE(ABORT)).
 * Messages start with "TaskKo rule:" so api.php can show them to the user.
 */
function taskko_rules(): array
{
    $OPEN = "('open','bidding')";
    return [
        // users
        ['users', 'UPDATE', "NEW.role <> OLD.role",
            'A user role cannot be changed after registration.'],

        // verifications
        ['verifications', 'INSERT', "NOT EXISTS (SELECT 1 FROM users u WHERE u.user_id = NEW.user_id AND u.role = 'worker')",
            'Only worker accounts can submit a Barangay verification.'],
        ['verifications', 'INSERT', "NEW.reviewed_by IS NOT NULL AND NOT EXISTS (SELECT 1 FROM users u WHERE u.user_id = NEW.reviewed_by AND u.role = 'admin')",
            'Only a barangay admin can review a verification.'],
        ['verifications', 'UPDATE', "NEW.reviewed_by IS NOT NULL AND NOT EXISTS (SELECT 1 FROM users u WHERE u.user_id = NEW.reviewed_by AND u.role = 'admin')",
            'Only a barangay admin can review a verification.'],

        // tasks
        ['tasks', 'INSERT', "NOT EXISTS (SELECT 1 FROM users u WHERE u.user_id = NEW.client_id AND u.role = 'client' AND u.is_active = 1)",
            'Only active client accounts can post tasks.'],
        ['tasks', 'UPDATE', "OLD.status IN ('completed','cancelled') AND NEW.status <> OLD.status",
            'A completed or cancelled task cannot change status.'],
        ['tasks', 'UPDATE', "NEW.status = 'completed' AND OLD.status NOT IN ('in_progress','completed')",
            'Only a task that is in progress can be completed.'],
        ['tasks', 'UPDATE', "NEW.status IN ('in_progress','completed') AND (NEW.assigned_worker_id IS NULL OR NEW.agreed_price IS NULL)",
            'A hired task needs an assigned worker and an agreed price.'],
        ['tasks', 'UPDATE', "OLD.agreed_price IS NOT NULL AND (NEW.agreed_price IS NULL OR NEW.agreed_price <> OLD.agreed_price)",
            'The agreed price is locked once a worker is hired.'],
        ['tasks', 'UPDATE', "OLD.assigned_worker_id IS NOT NULL AND NEW.assigned_worker_id IS NOT NULL AND NEW.assigned_worker_id <> OLD.assigned_worker_id",
            'The hired worker cannot be changed once assigned.'],
        ['tasks', 'UPDATE', "NEW.status = 'in_progress' AND OLD.status <> 'in_progress' AND NOT EXISTS (SELECT 1 FROM bids b WHERE b.task_id = NEW.task_id AND b.worker_id = NEW.assigned_worker_id AND b.status = 'accepted' AND b.amount = NEW.agreed_price)",
            'A task can only be hired out through an accepted bid at the agreed price.'],

        // bids
        ['bids', 'INSERT', "NOT EXISTS (SELECT 1 FROM users u WHERE u.user_id = NEW.worker_id AND u.role = 'worker' AND u.is_active = 1)",
            'Only active worker accounts can place bids.'],
        ['bids', 'INSERT', "NOT EXISTS (SELECT 1 FROM verifications v WHERE v.user_id = NEW.worker_id AND v.status = 'approved')",
            'Only Barangay-verified workers can bid.'],
        ['bids', 'INSERT', "NOT EXISTS (SELECT 1 FROM tasks t WHERE t.task_id = NEW.task_id AND t.status IN $OPEN)",
            'Bids can only be placed on open tasks.'],

        // payments
        ['payments', 'INSERT', "NOT EXISTS (SELECT 1 FROM tasks t WHERE t.task_id = NEW.task_id AND t.status = 'completed' AND t.client_id = NEW.payer_id AND t.assigned_worker_id = NEW.payee_id AND t.agreed_price = NEW.amount)",
            'A payment must be from the client to the hired worker for the agreed price of a completed task.'],

        // reviews
        ['reviews', 'INSERT', "NEW.reviewer_id = NEW.reviewee_id",
            'You cannot review yourself.'],
        ['reviews', 'INSERT', "NOT EXISTS (SELECT 1 FROM tasks t WHERE t.task_id = NEW.task_id AND t.status = 'completed' AND ((t.client_id = NEW.reviewer_id AND t.assigned_worker_id = NEW.reviewee_id) OR (t.client_id = NEW.reviewee_id AND t.assigned_worker_id = NEW.reviewer_id)))",
            'Only the client and the hired worker of a completed task can review each other.'],

        // conversations / messages
        ['conversations', 'INSERT', "NEW.client_id = NEW.worker_id",
            'A conversation needs two different people.'],
        ['messages', 'INSERT', "NOT EXISTS (SELECT 1 FROM conversations c WHERE c.conversation_id = NEW.conversation_id AND (NEW.sender_id = c.client_id OR NEW.sender_id = c.worker_id))",
            'Only the two people in a conversation can send messages in it.'],
    ];
}

/** Turns taskko_rules() into one BEFORE trigger per (table, event). */
function taskko_triggers(string $driver): array
{
    $groups = [];
    foreach (taskko_rules() as [$table, $event, $cond, $msg]) {
        $groups["$table|$event"][] = [$cond, str_replace("'", "''", 'TaskKo rule: ' . $msg)];
    }
    $sql = [];
    foreach ($groups as $key => $rules) {
        [$table, $event] = explode('|', $key);
        $name = 'trg_' . $table . '_b' . strtolower($event[0]);
        if ($driver === 'mysql') {
            $body = '';
            foreach ($rules as [$cond, $msg]) {
                $body .= "  IF ($cond) THEN\n    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '$msg';\n  END IF;\n";
            }
            $sql[] = "CREATE TRIGGER $name BEFORE $event ON $table FOR EACH ROW\nBEGIN\n$body" . 'END';
        } else {
            $body = '';
            foreach ($rules as [$cond, $msg]) {
                $body .= "  SELECT RAISE(ABORT, '$msg') WHERE $cond;\n";
            }
            $sql[] = "CREATE TRIGGER $name BEFORE $event ON $table\nBEGIN\n$body" . 'END';
        }
    }
    return $sql;
}
