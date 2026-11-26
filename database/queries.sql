-- ============================================================================
-- TaskKo - required database queries (MySQL / MariaDB; most also run on SQLite)
-- Run in phpMyAdmin (SQL tab, one section at a time) or all at once with:
--     php database/run_queries.php
-- Sections start with "-- @section" ; sections marked "EXPECT ERROR" must be rejected by the database.
-- ============================================================================

-- @section 1. MULTI-TABLE JOIN (tasks + categories + client + hired worker + payment)
SELECT t.task_id, t.title, c.name AS category,
       cl.first_name AS client, w.first_name AS worker,
       t.agreed_price, p.method, p.paid_at
FROM tasks t
JOIN categories c ON c.category_id = t.category_id
JOIN users cl     ON cl.user_id    = t.client_id
JOIN users w      ON w.user_id     = t.assigned_worker_id
JOIN payments p   ON p.task_id     = t.task_id
WHERE t.status = 'completed'
ORDER BY p.paid_at DESC
LIMIT 10;

-- @section 2. AGGREGATE with GROUP BY + HAVING (workers with at least 2 completed jobs)
SELECT w.user_id, w.first_name, w.last_name,
       COUNT(*)                     AS jobs_completed,
       SUM(t.agreed_price)          AS total_earned,
       ROUND(AVG(t.agreed_price),2) AS avg_price
FROM tasks t
JOIN users w ON w.user_id = t.assigned_worker_id
WHERE t.status = 'completed'
GROUP BY w.user_id, w.first_name, w.last_name
HAVING COUNT(*) >= 2
ORDER BY jobs_completed DESC, total_earned DESC;

-- @section 2b. GROUP BY + HAVING (payment methods whose total is above PHP 5,000)
SELECT method, COUNT(*) AS payments, SUM(amount) AS total_paid
FROM payments
GROUP BY method
HAVING SUM(amount) > 5000
ORDER BY total_paid DESC;

-- @section 3. SUBQUERY (a) - tasks with a budget above the average budget
SELECT task_id, title, budget, status
FROM tasks
WHERE budget > (SELECT AVG(budget) FROM tasks)
ORDER BY budget DESC;

-- @section 3b. SUBQUERY (b) - verified workers who have never been hired (no accepted bid)
SELECT u.user_id, u.first_name, u.last_name, u.purok
FROM users u
WHERE u.role = 'worker'
  AND u.user_id IN     (SELECT v.user_id FROM verifications v WHERE v.status = 'approved')
  AND u.user_id NOT IN (SELECT b.worker_id FROM bids b WHERE b.status = 'accepted');

-- @section 4. VIEWS
SELECT * FROM v_worker_leaderboard WHERE jobs_completed > 0 ORDER BY total_earned DESC LIMIT 10;
SELECT * FROM v_category_stats WHERE total_tasks > 0 ORDER BY total_tasks DESC LIMIT 10;
SELECT * FROM v_task_overview WHERE status IN ('open','bidding','in_progress') ORDER BY created_at DESC;

-- @section 5. TRANSACTION - hire a worker (all-or-nothing). Ends with ROLLBACK so it can be re-run; use COMMIT to keep.
START TRANSACTION;
UPDATE bids  SET status = 'accepted' WHERE bid_id = 1;
UPDATE bids  SET status = 'rejected' WHERE task_id = 1 AND status = 'pending';
UPDATE tasks SET status = 'in_progress',
                 assigned_worker_id = (SELECT worker_id FROM bids WHERE bid_id = 1),
                 agreed_price       = (SELECT amount    FROM bids WHERE bid_id = 1)
WHERE task_id = 1;
SELECT task_id, status, assigned_worker_id, agreed_price FROM tasks WHERE task_id = 1;
ROLLBACK;
SELECT task_id, status, assigned_worker_id, agreed_price FROM tasks WHERE task_id = 1;

-- @section 5b. TRANSACTION that fails half-way: the trigger rejects the wrong price, ROLLBACK undoes the first UPDATE too. EXPECT ERROR
START TRANSACTION;
UPDATE bids  SET status = 'accepted' WHERE bid_id = 1;
UPDATE tasks SET status = 'in_progress', assigned_worker_id = 3, agreed_price = 1 WHERE task_id = 1;
ROLLBACK;
SELECT bid_id, status FROM bids WHERE bid_id = 1;

-- @section 6. CRUD on one row (create, read, update, delete)
INSERT INTO tasks (client_id, category_id, title, description, budget, urgency, location, payment_method, status, created_at)
VALUES (2, 1, 'DEMO task - delete me', 'Created from queries.sql', 100, 'Flexible', 'Purok 3', 'cash', 'open', '2026-01-01 08:00:00');
SELECT task_id, title, budget, status FROM tasks WHERE title = 'DEMO task - delete me';
UPDATE tasks SET budget = 150 WHERE title = 'DEMO task - delete me';
SELECT task_id, title, budget, status FROM tasks WHERE title = 'DEMO task - delete me';
DELETE FROM tasks WHERE title = 'DEMO task - delete me';
SELECT COUNT(*) AS demo_rows_left FROM tasks WHERE title = 'DEMO task - delete me';

-- ============================================================================
-- CONSTRAINT / BUSINESS RULE TESTS. Every statement below MUST be rejected by the database (EXPECT ERROR).
-- ============================================================================

-- @section T1. UNIQUE key: the same worker cannot bid twice on one task. EXPECT ERROR
INSERT INTO bids (task_id, worker_id, amount, message, status, created_at) VALUES (1, 3, 200, 'again', 'pending', '2026-01-01 08:00:00');

-- @section T2. TRIGGER: an unverified worker (Bong, verification pending) cannot bid. EXPECT ERROR
INSERT INTO bids (task_id, worker_id, amount, message, status, created_at)
VALUES (2, (SELECT user_id FROM users WHERE email = 'bong@sicsican.ph'), 400, 'please', 'pending', '2026-01-01 08:00:00');

-- @section T3. CHECK: a rating must be 1 to 5. EXPECT ERROR
UPDATE reviews SET rating = 6 WHERE review_id = 1;

-- @section T4. CHECK: a task budget must be greater than zero. EXPECT ERROR
UPDATE tasks SET budget = -5 WHERE task_id = 2;

-- @section T5. CHECK: a GCash / Maya payment must carry a reference number. EXPECT ERROR
UPDATE payments SET method = 'gcash', reference_no = NULL WHERE payment_id = 1;

-- @section T6. TRIGGER: the agreed price is locked once a worker is hired. EXPECT ERROR
UPDATE tasks SET agreed_price = 999 WHERE task_id = 3;

-- @section T7. TRIGGER: only an in-progress task can be completed (task 2 is still open). EXPECT ERROR
UPDATE tasks SET status = 'completed', completed_at = '2026-01-01 08:00:00' WHERE task_id = 2;

-- @section T8. TRIGGER: only the client and the hired worker can review a completed task. EXPECT ERROR
INSERT INTO reviews (task_id, reviewer_id, reviewee_id, rating, comment, created_at)
VALUES (8, (SELECT user_id FROM users WHERE email = 'lita@sicsican.ph'), 4, 5, 'not my job', '2026-01-01 08:00:00');

-- @section T9. FOREIGN KEY: a task needs an existing category. EXPECT ERROR
INSERT INTO tasks (client_id, category_id, title, budget, created_at) VALUES (2, 9999, 'bad category', 100, '2026-01-01 08:00:00');

-- @section T10. ENUM / CHECK: invalid task status. EXPECT ERROR
UPDATE tasks SET status = 'finished' WHERE task_id = 2;
