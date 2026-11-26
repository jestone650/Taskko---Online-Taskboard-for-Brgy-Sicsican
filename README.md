# TaskKo — Barangay Sicsican Online Taskboard

Working web app for the TaskKo case study: PHP + MySQL (XAMPP), with an automatic SQLite fallback.

## Run it with XAMPP

1. Copy this whole `taskko` folder into `C:\xampp\htdocs\`.
2. Open the XAMPP Control Panel and start **Apache** and **MySQL**.
3. Visit **http://localhost/taskko**.

The database `taskko_db`, its 12 tables, 3 views, triggers and the demo data are created automatically on first visit.

If your MySQL `root` account has a password, put it in `config.php` (`'pass' => '...'`).
If MySQL can't be reached, TaskKo uses the SQLite file `data/taskko.sqlite` instead.
The sidebar footer shows which database is in use.

To set up the database by hand instead, open phpMyAdmin → **Import** → choose `database/taskko.sql`.

## Requirements checklist (IT8 Final Drill)

| Requirement | Where |
|---|---|
| >= 5 tables with keys and relationships | 12 tables in `database/schema.php` (PK, FK, UNIQUE, composite PK) |
| Business rules in the database | CHECK / ENUM / UNIQUE / FK + 10 triggers (`taskko_rules()` in `schema.php`), list in `docs/BUSINESS_RULES.md` |
| 40-50 sample rows per table | `database/seed.php` -> `database/taskko.sql` (users 45, verifications 42, categories 40, skills 45, worker_skills 45, tasks 50, bids 50, payments 40, reviews 45, conversations 43, messages 48, notifications 42) |
| CRUD | App screens + `database/queries.sql` section 6 |
| Multi-table join, GROUP BY + HAVING, subquery, view, transaction | `database/queries.sql` sections 1, 2, 3, 4, 5 |
| Test of a constraint / business rule | `database/queries.sql` sections T1-T10 |
| ER diagram, sequence diagrams, rules (images) | `docs/*.png` |
| AI-use log, contributions, video checklist | `docs/AI_USE_LOG.md`, `docs/CONTRIBUTIONS.md`, `docs/VIDEO_CHECKLIST.md` |

Run all required queries and rule tests from the command line (great for the video):

```
C:\xampp\php\php.exe database\run_queries.php        (all sections)
C:\xampp\php\php.exe database\run_queries.php T2     (one section)
```

For the submission set `'driver' => 'mysql'` in `config.php` so the demo cannot silently fall back to SQLite.
Re-import `database/taskko.sql` in phpMyAdmin to reset everything (it drops and recreates the tables, views and triggers).

## Demo accounts

| Email | Password | Role |
|---|---|---|
| maria@sicsican.ph | 1234 | Client (resident) |
| juan@sicsican.ph | 1234 | Worker (verified) |
| bong@sicsican.ph | 1234 | Worker (verification pending) |
| admin@sicsican.ph | admin | Barangay admin |

Other demo users (`carlo`, `pedro`, `rolly`, `ana`, `lita`, `rosa`, `tony`, `nena` @sicsican.ph) also use `1234`.

## What works

- **Accounts:** register as Client or Worker, sign in/out, edit your profile and change your password. Passwords are stored as bcrypt hashes.
- **Post a task:** set a title, category, budget, urgency, location and payment method (Cash, GCash or Maya).
- **Instant budget bidding:** verified workers accept the client's price or send a counter-offer. They can also update or withdraw a bid.
- **Hire:** the client accepts a bid. The price is locked, the other bids are declined, and a chat opens automatically.
- **Complete and pay:** the client marks the task done and records the payment (a GCash or Maya reference number is required).
- **Mutual reviews:** after completion, client and worker rate each other from 1 to 5 stars. Ratings are averaged on profiles.
- **Barangay verification:** workers submit a valid ID and Barangay Clearance number. The admin approves or rejects. Only verified workers can bid.
- **Messages:** client ↔ worker chat with unread counts. It refreshes every 5 s, which keeps data use low.
- **Notifications:** alerts for new bids, hiring, payment, reviews and verification results.
- **Admin panel:** review verifications, activate or deactivate users, and search or remove tasks.
- **Mobile-friendly** layout with a slide-out menu.

## Files

```
taskko/
├── index.html            UI (screens & modals)
├── assets/style.css      design system from the prototype + responsive layout
├── assets/app.js         front-end logic (talks to api.php)
├── api.php               JSON API — all business rules & permission checks
├── db.php                PDO connection, auto-create schema + seed
├── config.php            database settings
├── database/schema.php   tables, views, business-rule triggers (MySQL & SQLite)
├── database/seed.php     demo data (40-50 rows per table)
├── database/taskko.sql   MySQL dump for phpMyAdmin import (tables, data, views, triggers)
├── database/queries.sql  required queries + constraint tests
├── database/run_queries.php    runs queries.sql and prints results
├── database/export_mysql.php   regenerates taskko.sql (run after changing schema or seed)
└── docs/                 ER diagram, business rules, sequence diagrams, AI log, contributions
```

To reset the demo data, delete `data/taskko.sqlite` (SQLite) or drop `taskko_db` in phpMyAdmin (MySQL). It is rebuilt on the next visit.
