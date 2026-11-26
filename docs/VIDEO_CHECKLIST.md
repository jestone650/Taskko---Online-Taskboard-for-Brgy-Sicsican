# Video checklist (15-20 minutes, <= 480p, every member speaks)

| # | Required item | What to show in TaskKo |
|---|---------------|------------------------|
| 1 | Problem, users, sequence diagram | `docs/Sequence_Hire_And_Pay.png`, `docs/Sequence_Worker_Verification.png`; clients, workers, admin |
| 2 | ER diagram, tables, keys, rules | `docs/ER_Diagram.png`, `docs/Business_Rules.png` |
| 3 | An action in the app and its effect in the DB | Post a task as maria@sicsican.ph, then show the new row in phpMyAdmin (`tasks`, `notifications`) |
| 4 | Required queries | `database/queries.sql` sections 1-6, or `php database/run_queries.php` |
| 5 | Test a constraint / rule | Sections T1-T10 (e.g. T2: unverified worker cannot bid; T6: agreed price locked) |
| 6 | Each member's individual task | State your name, then: what was asked, what you did and why, expected vs obtained, how you checked. Use a COPY of the database |
| 7 | AI use, checking, one limitation | `docs/AI_USE_LOG.md` |

Tips: set `'driver' => 'mysql'` in `config.php` so the demo uses MySQL (the sidebar footer shows the driver). Do not use AI during the individual demonstration.
