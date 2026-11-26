<?php
declare(strict_types=1);

/**
 * Runs every section of database/queries.sql and prints the results (handy for the demo video).
 *   php database/run_queries.php            all sections
 *   php database/run_queries.php T2         only sections whose title starts with "T2"
 * Uses the same connection settings as the app (config.php).
 */
if (PHP_SAPI !== 'cli') exit('Run this from the command line.');
require __DIR__ . '/../db.php';

$pdo = db();
$sqlite = db_driver() === 'sqlite';
echo "Database driver: " . db_driver() . "\n";
$filter = $argv[1] ?? null;

// Split the file into sections.
$sections = []; $cur = null;
foreach (file(__DIR__ . '/queries.sql') as $line) {
    if (preg_match('/^-- @section (.+)$/', rtrim($line), $m)) { $cur = trim($m[1]); $sections[$cur] = ''; continue; }
    if ($cur === null || preg_match('/^\s*--/', $line)) continue;
    $sections[$cur] .= $line;
}

function table(array $rows): void
{
    if (!$rows) { echo "  (no rows)\n"; return; }
    $cols = array_keys($rows[0]);
    $w = [];
    foreach ($cols as $c) $w[$c] = max(mb_strlen($c), ...array_map(fn($r) => mb_strlen((string)$r[$c]), $rows));
    $w = array_map(fn($x) => min($x, 40), $w);
    $fmt = fn(array $r) => '  ' . implode(' | ', array_map(fn($c) => str_pad(mb_substr((string)($r[$c] ?? 'NULL'), 0, 40), $w[$c]), $cols));
    echo $fmt(array_combine($cols, $cols)) . "\n  " . implode('-+-', array_map(fn($c) => str_repeat('-', $w[$c]), $cols)) . "\n";
    foreach (array_slice($rows, 0, 15) as $r) echo $fmt($r) . "\n";
    if (count($rows) > 15) echo '  ... ' . (count($rows) - 15) . " more rows\n";
}

$pass = $fail = 0;
foreach ($sections as $title => $body) {
    if ($filter !== null && stripos($title, $filter) !== 0) continue;
    $expectError = str_contains($title, 'EXPECT ERROR');
    echo "\n=== $title ===\n";
    $gotError = false;
    foreach (array_filter(array_map('trim', preg_split('/;\s*(\n|$)/', $body))) as $sql) {
        if ($sqlite) $sql = preg_replace('/^START TRANSACTION$/i', 'BEGIN', $sql);
        echo "> " . preg_replace('/\s+/', ' ', mb_substr($sql, 0, 150)) . "\n";
        try {
            $st = $pdo->query($sql);
            if ($st && $st->columnCount() > 0) table($st->fetchAll());
        } catch (Throwable $e) {
            $gotError = true;
            $msg = preg_match('/TaskKo rule: (.+)$/s', $e->getMessage(), $m) ? 'TaskKo rule: ' . $m[1] : preg_replace('/^SQLSTATE\[[^\]]+\]:?\s*/', '', $e->getMessage());
            echo "  REJECTED BY DATABASE: $msg\n";
        }
    }
    if ($pdo->inTransaction()) $pdo->rollBack();
    if ($expectError) {
        echo $gotError ? "  RESULT: PASS (the rule held)\n" : "  RESULT: FAIL (nothing was rejected!)\n";
        $gotError ? $pass++ : $fail++;
    }
}
echo "\nRule tests: $pass passed, $fail failed\n";
exit($fail ? 1 : 0);
