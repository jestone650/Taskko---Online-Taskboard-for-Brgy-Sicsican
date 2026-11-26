# Business rules enforced in the database

| # | Table | Rule | Enforced by |
|---|---|---|---|
| BR1 | users | Email must look like an email; role is client / worker / admin; role cannot change after sign-up. | CHECK + ENUM + trigger trg_users_bu |
| BR2 | verifications | Only workers submit a Barangay verification; only an admin can review it. | trigger trg_verifications_bi / _bu |
| BR3 | tasks | Only active clients post tasks; budget must be greater than 0; category must exist. | trigger trg_tasks_bi, CHECK chk_tasks_budget, FOREIGN KEY |
| BR4 | bids | Only active, Barangay-verified workers can bid, and only on open/bidding tasks. | trigger trg_bids_bi |
| BR5 | bids | A worker can bid only once per task; amount must be greater than 0. | UNIQUE (task_id, worker_id), CHECK chk_bids_amount |
| BR6 | tasks | Hiring needs an accepted bid at the same price; a hired task must have a worker and agreed price. | trigger trg_tasks_bu |
| BR7 | tasks | The agreed price and the hired worker are locked once set. | trigger trg_tasks_bu |
| BR8 | tasks | Status flow: open/bidding -> in_progress -> completed; completed/cancelled are final. | trigger trg_tasks_bu + ENUM |
| BR9 | payments | One payment per task; payer = client, payee = hired worker, amount = agreed price, task completed. | UNIQUE (task_id) + trigger trg_payments_bi |
| BR10 | payments | GCash / Maya payments must carry a reference number. | CHECK chk_payments_ref |
| BR11 | reviews | Rating 1 to 5; only the client and hired worker of a completed task review each other, once each. | CHECK + UNIQUE (task_id, reviewer_id) + trigger trg_reviews_bi |
| BR12 | conversations / messages | A conversation joins two different people (one per pair); only they can send messages; no empty messages. | UNIQUE + triggers + CHECK chk_messages_body |
| BR13 | all tables | Deleting a user or task removes dependent rows (CASCADE); a deleted hired worker is set to NULL, not orphaned. | FOREIGN KEY ... ON DELETE |

Triggers raise `TaskKo rule: ...` errors (MySQL `SIGNAL SQLSTATE '45000'`, SQLite `RAISE(ABORT)`); `api.php` shows that text to the user. See `database/schema.php` (`taskko_rules()`) and the test section of `database/queries.sql`.
