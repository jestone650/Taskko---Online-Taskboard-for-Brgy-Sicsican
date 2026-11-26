# AI-use and verification log

> Fill in one row per significant AI use. Every member must be able to explain what is in here.
> Entry 1 below is already written (it records the database-requirements pass on this project). Entries 2+ are for your own earlier / later AI use - replace the placeholders honestly.

| # | Task | Tool | What was accepted / changed | How it was checked | Problem found and corrected |
|---|------|------|-----------------------------|--------------------|-----------------------------|
| 1 | Bring the database up to the IT8 requirements: 40-50 rows per table, CHECK constraints, triggers, 3 views, `queries.sql`, constraint tests | Claude (Anthropic) | Accepted: expanded seed data, 10 triggers, CHECKs, views, query file, diagrams. Changed by the group: _(write what you edited)_ | Seeded a fresh SQLite database (all 12 tables counted, 40-50 rows each); ran every section of `queries.sql` with `php database/run_queries.php` (11/11 rule tests rejected as expected); drove the real app flow over HTTP (post, bid, hire, pay, review); read the generated MySQL dump | Raw trigger error text was shown to users -> `api.php` now shows only the rule message. Rule order in `tasks` trigger gave a misleading message for T7 -> reordered. MySQL not available in the sandbox, so **re-run on your own XAMPP MySQL and note the result here** |
| 2 | _(e.g. first version of the PHP API / UI)_ | _(tool)_ | | | |
| 3 | | | | | |

## Known limitations to mention in the video
- Triggers were tested on SQLite in development; MySQL trigger syntax (`SIGNAL`) must be confirmed on your XAMPP install.
- Demo data dates are relative to the day the database is created.
- Passwords are bcrypt hashes of simple demo passwords ("1234" / "admin").
