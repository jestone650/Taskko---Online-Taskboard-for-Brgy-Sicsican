<?php
/**
 * TaskKo database settings.
 *
 * driver:
 *   'mysql'  - use MySQL / MariaDB only (XAMPP, phpMyAdmin)
 *   'sqlite' - use the local file in data/taskko.sqlite (no server needed)
 *   'auto'   - try MySQL first; if it can't connect, fall back to SQLite
 *
 * The database and all tables are created automatically on first run,
 * together with demo data. You can also import database/taskko.sql in phpMyAdmin.
 */
return [
    'driver' => 'mysql',

    'mysql' => [
        'host'   => '127.0.0.1',
        'port'   => 3307,
        'dbname' => 'taskko_db',
        'user'   => 'root',
        'pass'   => '',          // put your MySQL root password here if you have one
    ],

    'sqlite' => [
        'path' => __DIR__ . '/data/taskko.sqlite',
    ],

    'timezone' => 'Asia/Manila',
];
