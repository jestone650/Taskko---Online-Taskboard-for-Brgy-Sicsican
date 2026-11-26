<?php
declare(strict_types=1);

/**
 * Regenerates database/taskko.sql (MySQL schema + demo data) for importing in phpMyAdmin.
 * Run:  C:\xampp\php\php.exe database\export_mysql.php
 */
if (PHP_SAPI !== 'cli') exit('Run this from the command line.');

require __DIR__ . '/schema.php';
require __DIR__ . '/seed.php';
date_default_timezone_set('Asia/Manila');

// Build the demo data in a throwaway in-memory database, then dump it as MySQL INSERTs.
$mem = new PDO('sqlite::memory:', null, null, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC]);
foreach (taskko_schema('sqlite') as $sql) $mem->exec($sql);
taskko_seed($mem);

$out = "-- TaskKo: Barangay Sicsican Online Taskboard\n-- MySQL schema + demo data. Import in phpMyAdmin (or the app creates it automatically).\n"
     . "-- Generated " . date('Y-m-d H:i') . "\n\n"
     . "CREATE DATABASE IF NOT EXISTS `taskko_db` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;\nUSE `taskko_db`;\n\n"
     . "SET FOREIGN_KEY_CHECKS = 0;\n";
$views = ['v_task_overview', 'v_worker_leaderboard', 'v_category_stats'];
$tables = ['notifications', 'messages', 'conversations', 'reviews', 'payments', 'bids', 'tasks', 'worker_skills', 'skills', 'categories', 'verifications', 'users'];
foreach ($views as $v) $out .= "DROP VIEW IF EXISTS `$v`;\n";
foreach ($tables as $t) $out .= "DROP TABLE IF EXISTS `$t`;\n";
$out .= "SET FOREIGN_KEY_CHECKS = 1;\n\n";

// Tables, indexes and views first; triggers go AFTER the data load (see the end of this file).
$triggers = [];
foreach (taskko_schema('mysql') as $sql) {
    $sql = preg_replace('/^ {8,9}/m', '', $sql);
    if (str_starts_with($sql, 'CREATE TRIGGER')) { $triggers[] = $sql; continue; }
    $out .= $sql . ";\n\n";
}

foreach (array_reverse($tables) as $t) {
    $rows = $mem->query("SELECT * FROM $t")->fetchAll();
    if (!$rows) continue;
    $cols = '`' . implode('`, `', array_keys($rows[0])) . '`';
    $vals = array_map(fn($r) => '(' . implode(', ', array_map(
        fn($v) => $v === null ? 'NULL' : (is_int($v) || is_float($v) ? (string)$v : "'" . str_replace(["\\", "'"], ["\\\\", "''"], (string)$v) . "'"),
        $r
    )) . ')', $rows);
    $out .= "INSERT INTO `$t` ($cols) VALUES\n" . implode(",\n", $vals) . ";\n\n";
}

// Triggers last, so the INSERTs above are not blocked while history is being loaded.
$out .= "-- Business rules enforced by the database (triggers)\nDELIMITER $$\n";
foreach ($triggers as $t) $out .= $t . " $$\n\n";
$out .= "DELIMITER ;\n";

file_put_contents(__DIR__ . '/taskko.sql', $out);
echo "Wrote database/taskko.sql\n";
