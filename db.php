<?php
declare(strict_types=1);

require_once __DIR__ . '/database/schema.php';
require_once __DIR__ . '/database/seed.php';

/** Returns the shared PDO connection, creating the schema + demo data on first use. */
function db(): PDO
{
    static $pdo = null;
    if ($pdo) return $pdo;

    $cfg = require __DIR__ . '/config.php';
    date_default_timezone_set($cfg['timezone'] ?? 'Asia/Manila');

    $opts = [
        PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
    ];
    $driver = $cfg['driver'] ?? 'auto';

    if ($driver === 'mysql' || $driver === 'auto') {
        try {
            $m = $cfg['mysql'];
            $pdo = new PDO(
                "mysql:host={$m['host']};port={$m['port']};charset=utf8mb4",
                $m['user'], $m['pass'],
                $opts + [PDO::ATTR_EMULATE_PREPARES => false, PDO::ATTR_TIMEOUT => 3]
            );
            $db = str_replace('`', '', $m['dbname']);
            $pdo->exec("CREATE DATABASE IF NOT EXISTS `$db` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci");
            $pdo->exec("USE `$db`");
            $GLOBALS['TASKKO_DRIVER'] = 'mysql';
        } catch (PDOException $e) {
            if ($driver === 'mysql') throw $e;
            $pdo = null;
        }
    }

    if (!$pdo) {
        $path = $cfg['sqlite']['path'];
        if (!is_dir(dirname($path))) mkdir(dirname($path), 0775, true);
        $pdo = new PDO('sqlite:' . $path, null, null, $opts);
        $pdo->exec('PRAGMA foreign_keys = ON');
        $pdo->exec('PRAGMA journal_mode = WAL');
        $GLOBALS['TASKKO_DRIVER'] = 'sqlite';
    }

    if (!taskko_is_installed($pdo)) {
        taskko_install($pdo, $GLOBALS['TASKKO_DRIVER']);
    }
    return $pdo;
}

function db_driver(): string
{
    db();
    return $GLOBALS['TASKKO_DRIVER'];
}

function taskko_is_installed(PDO $pdo): bool
{
    try {
        $pdo->query('SELECT 1 FROM users LIMIT 1');
        return true;
    } catch (PDOException $e) {
        return false;
    }
}

function taskko_install(PDO $pdo, string $driver): void
{
    foreach (taskko_schema($driver) as $sql) {
        $pdo->exec($sql);
    }
    $pdo->beginTransaction();
    try {
        taskko_seed($pdo);
        $pdo->commit();
    } catch (Throwable $e) {
        $pdo->rollBack();
        throw $e;
    }
}
