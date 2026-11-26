<?php
declare(strict_types=1);

/**
 * TaskKo JSON API.  Usage:  GET/POST api.php?action=<name>
 * POST bodies are JSON and must carry the header  X-TaskKo: 1  (basic CSRF guard).
 */

require __DIR__ . '/db.php';

session_start(['cookie_httponly' => true, 'cookie_samesite' => 'Lax']);
header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');

// ── helpers ─────────────────────────────────────────────────────────
function out(array $data, int $code = 200): never
{
    http_response_code($code);
    echo json_encode($data, JSON_UNESCAPED_UNICODE);
    exit;
}
function fail(string $msg, int $code = 400): never { out(['error' => $msg], $code); }

function input(): array
{
    static $in = null;
    if ($in === null) $in = (json_decode(file_get_contents('php://input') ?: '[]', true) ?: []) + $_GET;
    return $in;
}
function str(string $k, int $max = 255, bool $required = false, string $label = ''): string
{
    $v = trim((string)(input()[$k] ?? ''));
    if ($required && $v === '') fail(($label ?: ucfirst($k)) . ' is required.');
    if (mb_strlen($v) > $max) fail(($label ?: ucfirst($k)) . " must be at most $max characters.");
    return $v;
}
function int_in(string $k): int { return (int)(input()[$k] ?? 0); }
function now(): string { return date('Y-m-d H:i:s'); }

function q(string $sql, array $p = []): PDOStatement
{
    $s = db()->prepare($sql);
    $s->execute($p);
    return $s;
}
function one(string $sql, array $p = []): ?array { return q($sql, $p)->fetch() ?: null; }
function all(string $sql, array $p = []): array { return q($sql, $p)->fetchAll(); }
function val(string $sql, array $p = []) { return q($sql, $p)->fetchColumn(); }
function insert(string $table, array $row): int
{
    $cols = implode(',', array_keys($row));
    $marks = implode(',', array_fill(0, count($row), '?'));
    q("INSERT INTO $table ($cols) VALUES ($marks)", array_values($row));
    return (int)db()->lastInsertId();
}

/** Columns describing a user, including derived rating / verification. Alias the users table as u. */
const USER_COLS = "u.user_id, u.first_name, u.last_name, u.email, u.role, u.phone, u.purok, u.about, u.is_active, u.created_at,
    (SELECT v.status FROM verifications v WHERE v.user_id = u.user_id ORDER BY v.verification_id DESC LIMIT 1) AS verification_status,
    (SELECT ROUND(AVG(r.rating), 1) FROM reviews r WHERE r.reviewee_id = u.user_id) AS rating,
    (SELECT COUNT(*) FROM reviews r WHERE r.reviewee_id = u.user_id) AS review_count,
    (SELECT COUNT(*) FROM tasks t WHERE t.assigned_worker_id = u.user_id AND t.status = 'completed') AS jobs_done";

function shape_user(?array $u, bool $private = false): ?array
{
    if (!$u) return null;
    $out = [
        'id'           => (int)$u['user_id'],
        'first_name'   => $u['first_name'],
        'last_name'    => $u['last_name'],
        'name'         => $u['first_name'] . ' ' . $u['last_name'],
        'initials'     => strtoupper(mb_substr($u['first_name'], 0, 1) . mb_substr($u['last_name'], 0, 1)),
        'role'         => $u['role'],
        'purok'        => $u['purok'],
        'about'        => $u['about'],
        'verification' => $u['verification_status'] ?? null,
        'verified'     => ($u['verification_status'] ?? null) === 'approved',
        'rating'       => $u['rating'] !== null ? (float)$u['rating'] : null,
        'review_count' => (int)$u['review_count'],
        'jobs_done'    => (int)$u['jobs_done'],
        'is_active'    => (bool)$u['is_active'],
        'joined'       => $u['created_at'],
    ];
    if ($private) {
        $out['email'] = $u['email'];
        $out['phone'] = $u['phone'];
    }
    return $out;
}
function find_user(int $id): ?array { return one('SELECT ' . USER_COLS . ' FROM users u WHERE u.user_id = ?', [$id]); }

function me(): array
{
    static $me = null;
    if ($me) return $me;
    if (empty($_SESSION['uid'])) fail('Please sign in.', 401);
    $me = find_user((int)$_SESSION['uid']);
    if (!$me || !$me['is_active']) {
        session_destroy();
        fail('Your account is not active.', 401);
    }
    $me['user_id'] = (int)$me['user_id'];
    return $me;
}
function need_role(string ...$roles): array
{
    $u = me();
    if (!in_array($u['role'], $roles, true)) fail('You are not allowed to do that.', 403);
    return $u;
}
function full_name(int $uid): string
{
    $u = one('SELECT first_name, last_name FROM users WHERE user_id = ?', [$uid]);
    return $u ? $u['first_name'] . ' ' . $u['last_name'] : 'Someone';
}
function notify(int $userId, ?int $taskId, string $type, string $message): void
{
    insert('notifications', ['user_id' => $userId, 'task_id' => $taskId, 'type' => $type, 'message' => $message, 'is_read' => 0, 'created_at' => now()]);
}
function peso($n): string { return '₱' . number_format((float)$n, 0); }

function get_task(int $id): array
{
    $t = one('SELECT * FROM tasks WHERE task_id = ?', [$id]);
    if (!$t) fail('Task not found.', 404);
    foreach (['task_id', 'client_id', 'category_id', 'assigned_worker_id'] as $k) $t[$k] = $t[$k] === null ? null : (int)$t[$k];
    return $t;
}

/** Find or create the conversation between a client and a worker. */
function conversation_for(int $clientId, int $workerId, ?int $taskId): int
{
    $id = val('SELECT conversation_id FROM conversations WHERE client_id = ? AND worker_id = ?', [$clientId, $workerId]);
    if ($id) {
        if ($taskId) q('UPDATE conversations SET task_id = ? WHERE conversation_id = ?', [$taskId, $id]);
        return (int)$id;
    }
    return insert('conversations', ['client_id' => $clientId, 'worker_id' => $workerId, 'task_id' => $taskId, 'created_at' => now()]);
}

const URGENCY = ['Flexible', 'This week', 'Tomorrow', 'Today', 'ASAP'];
const PAY_METHODS = ['cash', 'gcash', 'maya'];

// ── routing ─────────────────────────────────────────────────────────
$action = $_GET['action'] ?? '';
$isPost = $_SERVER['REQUEST_METHOD'] === 'POST';
if ($isPost && ($_SERVER['HTTP_X_TASKKO'] ?? '') !== '1') fail('Bad request.', 400);

$writes = ['login', 'register', 'logout', 'task_create', 'task_cancel', 'task_delete', 'task_complete', 'bid_place', 'bid_withdraw',
    'bid_accept', 'review_create', 'profile_update', 'verification_submit', 'conversation_start', 'message_send',
    'notifications_read', 'admin_verify', 'admin_user_toggle'];
if (in_array($action, $writes, true) && !$isPost) fail('Use POST for this action.', 405);

try {
    switch ($action) {

    // ── auth ────────────────────────────────────────────────────
    case 'me':
        $u = empty($_SESSION['uid']) ? null : find_user((int)$_SESSION['uid']);
        out(['user' => ($u && $u['is_active']) ? shape_user($u, true) : null, 'driver' => db_driver()]);

    case 'login':
        $email = strtolower(str('email', 120, true, 'Email'));
        $pass = (string)(input()['password'] ?? '');
        $row = one('SELECT user_id, password_hash, is_active FROM users WHERE email = ?', [$email]);
        if (!$row || !password_verify($pass, $row['password_hash'])) fail('Invalid email or password.', 401);
        if (!$row['is_active']) fail('This account has been deactivated by the barangay admin.', 403);
        session_regenerate_id(true);
        $_SESSION['uid'] = (int)$row['user_id'];
        out(['user' => shape_user(find_user((int)$row['user_id']), true)]);

    case 'register':
        $first = str('first_name', 50, true, 'First name');
        $last  = str('last_name', 50, true, 'Last name');
        $email = strtolower(str('email', 120, true, 'Email'));
        $pass  = (string)(input()['password'] ?? '');
        $role  = input()['role'] ?? 'client';
        if (!filter_var($email, FILTER_VALIDATE_EMAIL)) fail('Please enter a valid email address.');
        if (strlen($pass) < 6) fail('Password must be at least 6 characters.');
        if (!in_array($role, ['client', 'worker'], true)) fail('Choose Client or Worker.');
        if (val('SELECT 1 FROM users WHERE email = ?', [$email])) fail('That email is already registered.');
        $id = insert('users', [
            'first_name' => $first, 'last_name' => $last, 'email' => $email,
            'password_hash' => password_hash($pass, PASSWORD_DEFAULT), 'role' => $role,
            'phone' => str('phone', 20), 'purok' => str('purok', 60) ?: 'Brgy. Sicsican',
            'about' => '', 'is_active' => 1, 'created_at' => now(),
        ]);
        session_regenerate_id(true);
        $_SESSION['uid'] = $id;
        out(['user' => shape_user(find_user($id), true)]);

    case 'logout':
        $_SESSION = [];
        session_destroy();
        out(['ok' => true]);

    // ── reference data / dashboard ──────────────────────────────
    case 'meta':
        out([
            'categories' => all('SELECT category_id AS id, name, description FROM categories ORDER BY category_id'),
            'skills'     => all('SELECT skill_id AS id, name, category_id FROM skills ORDER BY name'),
            'urgency'    => URGENCY,
            'driver'     => db_driver(),
        ]);

    case 'summary':
        $u = me();
        out([
            'unread_messages' => (int)val('SELECT COUNT(*) FROM messages m JOIN conversations c ON c.conversation_id = m.conversation_id
                WHERE (c.client_id = ? OR c.worker_id = ?) AND m.sender_id <> ? AND m.is_read = 0', [$u['user_id'], $u['user_id'], $u['user_id']]),
            'unread_notifications' => (int)val('SELECT COUNT(*) FROM notifications WHERE user_id = ? AND is_read = 0', [$u['user_id']]),
            'open_tasks' => (int)val("SELECT COUNT(*) FROM tasks WHERE status IN ('open','bidding')"),
        ]);

    case 'stats':
        $u = me();
        $uid = $u['user_id'];
        $s = [
            'open_tasks'     => (int)val("SELECT COUNT(*) FROM tasks WHERE status IN ('open','bidding')"),
            'workers'        => (int)val("SELECT COUNT(*) FROM users u WHERE role = 'worker' AND is_active = 1
                                  AND EXISTS (SELECT 1 FROM verifications v WHERE v.user_id = u.user_id AND v.status = 'approved')"),
            'completed'      => (int)val("SELECT COUNT(*) FROM tasks WHERE status = 'completed'"),
            'avg_rate'       => (float)val("SELECT COALESCE(AVG(agreed_price), AVG(budget), 0) FROM tasks WHERE status IN ('completed','in_progress')"),
        ];
        if ($u['role'] === 'client') {
            $s['my_active']  = (int)val("SELECT COUNT(*) FROM tasks WHERE client_id = ? AND status IN ('open','bidding','in_progress')", [$uid]);
            $s['my_spent']   = (float)val('SELECT COALESCE(SUM(amount),0) FROM payments WHERE payer_id = ?', [$uid]);
        } elseif ($u['role'] === 'worker') {
            $s['my_bids']    = (int)val("SELECT COUNT(*) FROM bids WHERE worker_id = ? AND status = 'pending'", [$uid]);
            $s['my_jobs']    = (int)val("SELECT COUNT(*) FROM tasks WHERE assigned_worker_id = ? AND status = 'in_progress'", [$uid]);
            $s['my_earned']  = (float)val('SELECT COALESCE(SUM(amount),0) FROM payments WHERE payee_id = ?', [$uid]);
        } else {
            $s['pending_verifications'] = (int)val("SELECT COUNT(*) FROM verifications WHERE status = 'pending'");
            $s['users'] = (int)val('SELECT COUNT(*) FROM users');
        }
        $s['categories'] = all("SELECT c.category_id AS id, c.name,
            (SELECT COUNT(*) FROM tasks t WHERE t.category_id = c.category_id AND t.status IN ('open','bidding')) AS open_count
            FROM categories c ORDER BY c.category_id");
        out($s);

    // ── tasks ───────────────────────────────────────────────────
    case 'tasks':
        $u = me();
        $where = [];
        $p = [];
        $status = input()['status'] ?? 'active';
        if ($status === 'active') $where[] = "t.status IN ('open','bidding')";
        elseif (in_array($status, ['open', 'bidding', 'in_progress', 'completed', 'cancelled'], true)) { $where[] = 't.status = ?'; $p[] = $status; }
        if ($cid = int_in('category_id')) { $where[] = 't.category_id = ?'; $p[] = $cid; }
        if ($text = str('q', 100)) { $where[] = '(t.title LIKE ? OR t.description LIKE ? OR t.location LIKE ?)'; array_push($p, "%$text%", "%$text%", "%$text%"); }
        $scope = input()['scope'] ?? '';
        if ($scope === 'posted')   { $where[] = 't.client_id = ?'; $p[] = $u['user_id']; }
        if ($scope === 'assigned') { $where[] = 't.assigned_worker_id = ?'; $p[] = $u['user_id']; }
        $limit = min(200, max(1, int_in('limit') ?: 100));
        $sql = "SELECT t.*, c.name AS category, cu.first_name AS client_first, cu.last_name AS client_last,
                    wu.first_name AS worker_first, wu.last_name AS worker_last,
                    (SELECT COUNT(*) FROM bids b WHERE b.task_id = t.task_id AND b.status IN ('pending','accepted')) AS bid_count,
                    (SELECT b.amount FROM bids b WHERE b.task_id = t.task_id AND b.worker_id = ? AND b.status IN ('pending','accepted')) AS my_bid
                FROM tasks t
                JOIN categories c ON c.category_id = t.category_id
                JOIN users cu ON cu.user_id = t.client_id
                LEFT JOIN users wu ON wu.user_id = t.assigned_worker_id"
            . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
            . " ORDER BY t.created_at DESC, t.task_id DESC LIMIT $limit";
        $rows = all($sql, array_merge([$u['user_id']], $p));
        out(['tasks' => array_map(fn($t) => [
            'id' => (int)$t['task_id'], 'title' => $t['title'], 'description' => $t['description'],
            'category_id' => (int)$t['category_id'], 'category' => $t['category'],
            'budget' => (float)$t['budget'], 'agreed_price' => $t['agreed_price'] !== null ? (float)$t['agreed_price'] : null,
            'urgency' => $t['urgency'], 'location' => $t['location'], 'payment_method' => $t['payment_method'],
            'status' => $t['status'], 'created_at' => $t['created_at'],
            'client_id' => (int)$t['client_id'], 'client' => $t['client_first'] . ' ' . $t['client_last'],
            'worker_id' => $t['assigned_worker_id'] !== null ? (int)$t['assigned_worker_id'] : null,
            'worker' => $t['worker_first'] ? $t['worker_first'] . ' ' . $t['worker_last'] : null,
            'bid_count' => (int)$t['bid_count'], 'my_bid' => $t['my_bid'] !== null ? (float)$t['my_bid'] : null,
        ], $rows)]);

    case 'task':
        $u = me();
        $t = get_task(int_in('id'));
        $bids = all('SELECT b.bid_id, b.amount, b.message, b.status AS bid_status, b.created_at AS bid_at, ' . USER_COLS . ' FROM bids b JOIN users u ON u.user_id = b.worker_id
                     WHERE b.task_id = ? AND b.status <> \'withdrawn\' ORDER BY b.amount ASC, b.created_at ASC', [$t['task_id']]);
        $reviews = all('SELECT r.*, u.first_name, u.last_name FROM reviews r JOIN users u ON u.user_id = r.reviewer_id WHERE r.task_id = ?', [$t['task_id']]);
        out([
            'task' => [
                'id' => $t['task_id'], 'title' => $t['title'], 'description' => $t['description'],
                'category_id' => $t['category_id'], 'category' => val('SELECT name FROM categories WHERE category_id = ?', [$t['category_id']]),
                'budget' => (float)$t['budget'], 'agreed_price' => $t['agreed_price'] !== null ? (float)$t['agreed_price'] : null,
                'urgency' => $t['urgency'], 'location' => $t['location'], 'payment_method' => $t['payment_method'],
                'status' => $t['status'], 'created_at' => $t['created_at'], 'completed_at' => $t['completed_at'],
            ],
            'client' => shape_user(find_user($t['client_id'])),
            'worker' => $t['assigned_worker_id'] ? shape_user(find_user($t['assigned_worker_id'])) : null,
            'bids' => array_map(fn($b) => [
                'id' => (int)$b['bid_id'], 'amount' => (float)$b['amount'], 'message' => $b['message'],
                'status' => $b['bid_status'], 'created_at' => $b['bid_at'], 'worker' => shape_user($b),
            ], $bids),
            'reviews' => array_map(fn($r) => [
                'reviewer_id' => (int)$r['reviewer_id'], 'reviewee_id' => (int)$r['reviewee_id'],
                'reviewer' => $r['first_name'] . ' ' . $r['last_name'], 'rating' => (int)$r['rating'],
                'comment' => $r['comment'], 'created_at' => $r['created_at'],
            ], $reviews),
            'payment' => one('SELECT amount, method, reference_no, status, paid_at FROM payments WHERE task_id = ?', [$t['task_id']]),
        ]);

    case 'task_create':
        $u = need_role('client');
        $title = str('title', 120, true, 'Task title');
        $budget = (float)(input()['budget'] ?? 0);
        $cid = int_in('category_id');
        $urgency = input()['urgency'] ?? 'Flexible';
        $pay = input()['payment_method'] ?? 'cash';
        if ($budget < 20 || $budget > 100000) fail('Budget must be between ₱20 and ₱100,000.');
        if (!val('SELECT 1 FROM categories WHERE category_id = ?', [$cid])) fail('Please choose a category.');
        if (!in_array($urgency, URGENCY, true)) fail('Invalid urgency.');
        if (!in_array($pay, PAY_METHODS, true)) fail('Invalid payment method.');
        $id = insert('tasks', [
            'client_id' => $u['user_id'], 'category_id' => $cid, 'title' => $title,
            'description' => str('description', 2000), 'budget' => $budget, 'urgency' => $urgency,
            'location' => str('location', 100) ?: ($u['purok'] ?: 'Brgy. Sicsican'), 'payment_method' => $pay,
            'status' => 'open', 'created_at' => now(),
        ]);
        out(['id' => $id]);

    case 'task_cancel':
        $u = need_role('client');
        $t = get_task(int_in('id'));
        if ($t['client_id'] !== $u['user_id']) fail('This is not your task.', 403);
        if (!in_array($t['status'], ['open', 'bidding'], true)) fail('Only open tasks can be cancelled.');
        db()->beginTransaction();
        q("UPDATE tasks SET status = 'cancelled' WHERE task_id = ?", [$t['task_id']]);
        foreach (all("SELECT worker_id FROM bids WHERE task_id = ? AND status = 'pending'", [$t['task_id']]) as $b) {
            notify((int)$b['worker_id'], $t['task_id'], 'cancelled', "\"{$t['title']}\" was cancelled by the client");
        }
        q("UPDATE bids SET status = 'rejected' WHERE task_id = ? AND status = 'pending'", [$t['task_id']]);
        db()->commit();
        out(['ok' => true]);

    case 'task_delete':
        need_role('admin');
        $t = get_task(int_in('id'));
        q('DELETE FROM tasks WHERE task_id = ?', [$t['task_id']]);
        notify($t['client_id'], null, 'removed', "Your task \"{$t['title']}\" was removed by the barangay admin");
        out(['ok' => true]);

    case 'task_complete':
        $u = need_role('client');
        $t = get_task(int_in('id'));
        if ($t['client_id'] !== $u['user_id']) fail('This is not your task.', 403);
        if ($t['status'] !== 'in_progress') fail('Only tasks in progress can be completed.');
        $method = input()['method'] ?? $t['payment_method'];
        if (!in_array($method, PAY_METHODS, true)) fail('Invalid payment method.');
        $ref = str('reference_no', 60);
        if ($method !== 'cash' && $ref === '') fail('Enter the ' . strtoupper($method) . ' reference number.');
        db()->beginTransaction();
        q("UPDATE tasks SET status = 'completed', completed_at = ? WHERE task_id = ?", [now(), $t['task_id']]);
        insert('payments', [
            'task_id' => $t['task_id'], 'payer_id' => $u['user_id'], 'payee_id' => $t['assigned_worker_id'],
            'amount' => $t['agreed_price'] ?? $t['budget'], 'method' => $method, 'reference_no' => $ref ?: null,
            'status' => 'paid', 'paid_at' => now(),
        ]);
        notify($t['assigned_worker_id'], $t['task_id'], 'completed',
            "\"{$t['title']}\" was marked complete — " . peso($t['agreed_price'] ?? $t['budget']) . ' paid via ' . strtoupper($method));
        db()->commit();
        out(['ok' => true]);

    // ── bids ────────────────────────────────────────────────────
    case 'bid_place':
        $u = need_role('worker');
        if ($u['verification_status'] !== 'approved') {
            fail('Only Barangay-verified workers can bid. Submit your Barangay Clearance in My Profile.', 403);
        }
        $t = get_task(int_in('task_id'));
        if (!in_array($t['status'], ['open', 'bidding'], true)) fail('This task is no longer accepting bids.');
        $amount = (float)(input()['amount'] ?? 0);
        if ($amount < 20 || $amount > 100000) fail('Enter a price between ₱20 and ₱100,000.');
        $msg = str('message', 255) ?: 'Ready to work!';
        $existing = one('SELECT bid_id FROM bids WHERE task_id = ? AND worker_id = ?', [$t['task_id'], $u['user_id']]);
        db()->beginTransaction();
        if ($existing) {
            q("UPDATE bids SET amount = ?, message = ?, status = 'pending', created_at = ? WHERE bid_id = ?", [$amount, $msg, now(), $existing['bid_id']]);
        } else {
            insert('bids', ['task_id' => $t['task_id'], 'worker_id' => $u['user_id'], 'amount' => $amount, 'message' => $msg, 'status' => 'pending', 'created_at' => now()]);
        }
        q("UPDATE tasks SET status = 'bidding' WHERE task_id = ? AND status = 'open'", [$t['task_id']]);
        notify($t['client_id'], $t['task_id'], 'bid', full_name($u['user_id']) . ' ' . ($existing ? 'updated their bid to ' : 'bid ') . peso($amount) . " on \"{$t['title']}\"");
        db()->commit();
        out(['ok' => true]);

    case 'bid_withdraw':
        $u = need_role('worker');
        $b = one("SELECT b.bid_id, b.task_id FROM bids b WHERE b.task_id = ? AND b.worker_id = ? AND b.status = 'pending'", [int_in('task_id'), $u['user_id']]);
        if (!$b) fail('You have no pending bid on this task.');
        q("UPDATE bids SET status = 'withdrawn' WHERE bid_id = ?", [$b['bid_id']]);
        if (!val("SELECT COUNT(*) FROM bids WHERE task_id = ? AND status = 'pending'", [$b['task_id']])) {
            q("UPDATE tasks SET status = 'open' WHERE task_id = ? AND status = 'bidding'", [$b['task_id']]);
        }
        out(['ok' => true]);

    case 'bid_accept':
        $u = need_role('client');
        $b = one('SELECT * FROM bids WHERE bid_id = ?', [int_in('bid_id')]);
        if (!$b) fail('Bid not found.', 404);
        $t = get_task((int)$b['task_id']);
        if ($t['client_id'] !== $u['user_id']) fail('This is not your task.', 403);
        if (!in_array($t['status'], ['open', 'bidding'], true) || $b['status'] !== 'pending') fail('This bid can no longer be accepted.');
        $wid = (int)$b['worker_id'];
        db()->beginTransaction();
        q("UPDATE bids SET status = 'accepted' WHERE bid_id = ?", [$b['bid_id']]);
        foreach (all("SELECT worker_id FROM bids WHERE task_id = ? AND status = 'pending' AND bid_id <> ?", [$t['task_id'], $b['bid_id']]) as $o) {
            notify((int)$o['worker_id'], $t['task_id'], 'bid_rejected', "Another worker was hired for \"{$t['title']}\"");
        }
        q("UPDATE bids SET status = 'rejected' WHERE task_id = ? AND status = 'pending'", [$t['task_id']]);
        // Price is locked here: agreed_price can no longer change.
        q("UPDATE tasks SET status = 'in_progress', assigned_worker_id = ?, agreed_price = ? WHERE task_id = ?", [$wid, $b['amount'], $t['task_id']]);
        $conv = conversation_for($u['user_id'], $wid, $t['task_id']);
        insert('messages', ['conversation_id' => $conv, 'sender_id' => $u['user_id'], 'is_read' => 0, 'sent_at' => now(),
            'body' => "Hi! I accepted your " . peso($b['amount']) . " bid for \"{$t['title']}\". Let's coordinate here."]);
        notify($wid, $t['task_id'], 'bid_accepted', 'Your ' . peso($b['amount']) . " bid on \"{$t['title']}\" was accepted!");
        db()->commit();
        out(['ok' => true, 'conversation_id' => $conv]);

    case 'my_bids':
        $u = need_role('worker');
        out(['bids' => array_map(fn($r) => [
            'task_id' => (int)$r['task_id'], 'title' => $r['title'], 'task_status' => $r['task_status'],
            'amount' => (float)$r['amount'], 'status' => $r['status'], 'created_at' => $r['created_at'], 'budget' => (float)$r['budget'],
        ], all('SELECT b.*, t.title, t.status AS task_status, t.budget FROM bids b JOIN tasks t ON t.task_id = b.task_id
                WHERE b.worker_id = ? ORDER BY b.created_at DESC', [$u['user_id']]))]);

    // ── reviews ─────────────────────────────────────────────────
    case 'review_create':
        $u = me();
        $t = get_task(int_in('task_id'));
        if ($t['status'] !== 'completed') fail('You can review only after the task is completed.');
        if ($u['user_id'] === $t['client_id']) $target = $t['assigned_worker_id'];
        elseif ($u['user_id'] === $t['assigned_worker_id']) $target = $t['client_id'];
        else fail('Only the client and the hired worker can review this task.', 403);
        $rating = int_in('rating');
        if ($rating < 1 || $rating > 5) fail('Please choose 1 to 5 stars.');
        if (val('SELECT 1 FROM reviews WHERE task_id = ? AND reviewer_id = ?', [$t['task_id'], $u['user_id']])) fail('You already reviewed this task.');
        insert('reviews', ['task_id' => $t['task_id'], 'reviewer_id' => $u['user_id'], 'reviewee_id' => $target,
            'rating' => $rating, 'comment' => str('comment', 1000), 'created_at' => now()]);
        notify($target, $t['task_id'], 'review', full_name($u['user_id']) . " left you a $rating-star review for \"{$t['title']}\"");
        out(['ok' => true]);

    // ── people ──────────────────────────────────────────────────
    case 'workers':
        me();
        $rows = all('SELECT ' . USER_COLS . " FROM users u WHERE u.role = 'worker' AND u.is_active = 1");
        $skills = [];
        foreach (all('SELECT ws.user_id, s.name FROM worker_skills ws JOIN skills s ON s.skill_id = ws.skill_id ORDER BY s.name') as $s) {
            $skills[(int)$s['user_id']][] = $s['name'];
        }
        $list = array_map(fn($r) => shape_user($r) + ['skills' => $skills[(int)$r['user_id']] ?? []], $rows);
        usort($list, fn($a, $b) => [$b['verified'], $b['rating'] ?? 0, $b['jobs_done']] <=> [$a['verified'], $a['rating'] ?? 0, $a['jobs_done']]);
        out(['workers' => $list]);

    case 'user':
        $viewer = me();
        $u = find_user(int_in('id'));
        if (!$u) fail('User not found.', 404);
        $id = (int)$u['user_id'];
        $isSelf = $id === $viewer['user_id'] || $viewer['role'] === 'admin';
        out([
            'user' => shape_user($u, $isSelf),
            'skills' => all('SELECT s.skill_id AS id, s.name FROM worker_skills ws JOIN skills s ON s.skill_id = ws.skill_id WHERE ws.user_id = ? ORDER BY s.name', [$id]),
            'reviews' => all('SELECT r.rating, r.comment, r.created_at, t.title AS task, u.first_name AS rf, u.last_name AS rl
                FROM reviews r JOIN users u ON u.user_id = r.reviewer_id JOIN tasks t ON t.task_id = r.task_id
                WHERE r.reviewee_id = ? ORDER BY r.created_at DESC', [$id]),
            'tasks_posted' => (int)val('SELECT COUNT(*) FROM tasks WHERE client_id = ?', [$id]),
            'verification' => $isSelf ? one('SELECT id_type, id_number, clearance_no, status, remarks, submitted_at, reviewed_at
                FROM verifications WHERE user_id = ? ORDER BY verification_id DESC LIMIT 1', [$id]) : null,
        ]);

    case 'profile_update':
        $u = me();
        $first = str('first_name', 50, true, 'First name');
        $last = str('last_name', 50, true, 'Last name');
        db()->beginTransaction();
        q('UPDATE users SET first_name = ?, last_name = ?, phone = ?, purok = ?, about = ? WHERE user_id = ?',
            [$first, $last, str('phone', 20), str('purok', 60), str('about', 1000), $u['user_id']]);
        if ($u['role'] === 'worker' && isset(input()['skills']) && is_array(input()['skills'])) {
            q('DELETE FROM worker_skills WHERE user_id = ?', [$u['user_id']]);
            foreach (array_unique(array_map('intval', input()['skills'])) as $sid) {
                if (val('SELECT 1 FROM skills WHERE skill_id = ?', [$sid])) insert('worker_skills', ['user_id' => $u['user_id'], 'skill_id' => $sid]);
            }
        }
        $newPass = (string)(input()['new_password'] ?? '');
        if ($newPass !== '') {
            $hash = val('SELECT password_hash FROM users WHERE user_id = ?', [$u['user_id']]);
            if (!password_verify((string)(input()['current_password'] ?? ''), $hash)) { db()->rollBack(); fail('Current password is incorrect.'); }
            if (strlen($newPass) < 6) { db()->rollBack(); fail('New password must be at least 6 characters.'); }
            q('UPDATE users SET password_hash = ? WHERE user_id = ?', [password_hash($newPass, PASSWORD_DEFAULT), $u['user_id']]);
        }
        db()->commit();
        out(['user' => shape_user(find_user($u['user_id']), true)]);

    case 'verification_submit':
        $u = need_role('worker');
        if (in_array($u['verification_status'], ['pending', 'approved'], true)) fail('Your verification is already ' . $u['verification_status'] . '.');
        insert('verifications', [
            'user_id' => $u['user_id'], 'id_type' => str('id_type', 60, true, 'ID type'), 'id_number' => str('id_number', 60, true, 'ID number'),
            'clearance_no' => str('clearance_no', 60, true, 'Barangay Clearance no.'), 'status' => 'pending', 'submitted_at' => now(),
        ]);
        foreach (all("SELECT user_id FROM users WHERE role = 'admin' AND is_active = 1") as $a) {
            notify((int)$a['user_id'], null, 'verification', full_name($u['user_id']) . ' submitted a Barangay Clearance for verification');
        }
        out(['ok' => true]);

    // ── messaging ───────────────────────────────────────────────
    case 'conversations':
        $u = me();
        $rows = all('SELECT c.*, t.title AS task_title,
                (SELECT body FROM messages m WHERE m.conversation_id = c.conversation_id ORDER BY m.message_id DESC LIMIT 1) AS last_body,
                (SELECT sent_at FROM messages m WHERE m.conversation_id = c.conversation_id ORDER BY m.message_id DESC LIMIT 1) AS last_at,
                (SELECT COUNT(*) FROM messages m WHERE m.conversation_id = c.conversation_id AND m.sender_id <> ? AND m.is_read = 0) AS unread
            FROM conversations c LEFT JOIN tasks t ON t.task_id = c.task_id
            WHERE c.client_id = ? OR c.worker_id = ?', [$u['user_id'], $u['user_id'], $u['user_id']]);
        $list = array_map(function ($c) use ($u) {
            $otherId = (int)$c['client_id'] === $u['user_id'] ? (int)$c['worker_id'] : (int)$c['client_id'];
            return [
                'id' => (int)$c['conversation_id'], 'other' => shape_user(find_user($otherId)),
                'task_id' => $c['task_id'] !== null ? (int)$c['task_id'] : null, 'task_title' => $c['task_title'],
                'last_body' => $c['last_body'], 'last_at' => $c['last_at'] ?? $c['created_at'], 'unread' => (int)$c['unread'],
            ];
        }, $rows);
        usort($list, fn($a, $b) => strcmp($b['last_at'], $a['last_at']));
        out(['conversations' => $list]);

    case 'conversation_start':
        $u = me();
        $other = find_user(int_in('user_id'));
        if (!$other) fail('User not found.', 404);
        $roles = [$u['role'], $other['role']];
        if ($roles === ['client', 'worker']) $id = conversation_for($u['user_id'], (int)$other['user_id'], int_in('task_id') ?: null);
        elseif ($roles === ['worker', 'client']) $id = conversation_for((int)$other['user_id'], $u['user_id'], int_in('task_id') ?: null);
        else fail('Chats are between a client and a worker.');
        out(['id' => $id]);

    case 'messages':
        $u = me();
        $cid = int_in('conversation_id');
        $c = one('SELECT * FROM conversations WHERE conversation_id = ? AND (client_id = ? OR worker_id = ?)', [$cid, $u['user_id'], $u['user_id']]);
        if (!$c) fail('Conversation not found.', 404);
        q('UPDATE messages SET is_read = 1 WHERE conversation_id = ? AND sender_id <> ? AND is_read = 0', [$cid, $u['user_id']]);
        out(['messages' => array_map(fn($m) => [
            'id' => (int)$m['message_id'], 'mine' => (int)$m['sender_id'] === $u['user_id'], 'body' => $m['body'], 'sent_at' => $m['sent_at'],
        ], all('SELECT * FROM messages WHERE conversation_id = ? AND message_id > ? ORDER BY message_id', [$cid, int_in('after')]))]);

    case 'message_send':
        $u = me();
        $cid = int_in('conversation_id');
        $c = one('SELECT * FROM conversations WHERE conversation_id = ? AND (client_id = ? OR worker_id = ?)', [$cid, $u['user_id'], $u['user_id']]);
        if (!$c) fail('Conversation not found.', 404);
        $body = str('body', 1000, true, 'Message');
        $id = insert('messages', ['conversation_id' => $cid, 'sender_id' => $u['user_id'], 'body' => $body, 'is_read' => 0, 'sent_at' => now()]);
        out(['id' => $id]);

    // ── notifications ───────────────────────────────────────────
    case 'notifications':
        $u = me();
        out(['notifications' => array_map(fn($n) => [
            'id' => (int)$n['notification_id'], 'task_id' => $n['task_id'] !== null ? (int)$n['task_id'] : null,
            'type' => $n['type'], 'message' => $n['message'], 'is_read' => (bool)$n['is_read'], 'created_at' => $n['created_at'],
        ], all('SELECT * FROM notifications WHERE user_id = ? ORDER BY notification_id DESC LIMIT 30', [$u['user_id']]))]);

    case 'notifications_read':
        $u = me();
        q('UPDATE notifications SET is_read = 1 WHERE user_id = ?', [$u['user_id']]);
        out(['ok' => true]);

    // ── admin ───────────────────────────────────────────────────
    case 'admin_users':
        need_role('admin');
        out(['users' => array_map(fn($r) => shape_user($r, true) + ['tasks_posted' => (int)$r['tasks_posted']],
            all('SELECT ' . USER_COLS . ', (SELECT COUNT(*) FROM tasks t WHERE t.client_id = u.user_id) AS tasks_posted FROM users u ORDER BY u.role, u.first_name'))]);

    case 'admin_verifications':
        need_role('admin');
        out(['verifications' => array_map(fn($v) => [
            'id' => (int)$v['verification_id'], 'user_id' => (int)$v['user_id'], 'name' => $v['first_name'] . ' ' . $v['last_name'],
            'purok' => $v['purok'], 'id_type' => $v['id_type'], 'id_number' => $v['id_number'], 'clearance_no' => $v['clearance_no'],
            'status' => $v['status'], 'remarks' => $v['remarks'], 'submitted_at' => $v['submitted_at'], 'reviewed_at' => $v['reviewed_at'],
        ], all("SELECT v.*, u.first_name, u.last_name, u.purok FROM verifications v JOIN users u ON u.user_id = v.user_id
                ORDER BY CASE v.status WHEN 'pending' THEN 0 ELSE 1 END, v.submitted_at DESC"))]);

    case 'admin_verify':
        $admin = need_role('admin');
        $v = one('SELECT * FROM verifications WHERE verification_id = ?', [int_in('id')]);
        if (!$v) fail('Verification not found.', 404);
        if ($v['status'] !== 'pending') fail('This request was already reviewed.');
        $decision = input()['decision'] ?? '';
        if (!in_array($decision, ['approved', 'rejected'], true)) fail('Invalid decision.');
        $remarks = str('remarks', 255);
        q('UPDATE verifications SET status = ?, remarks = ?, reviewed_by = ?, reviewed_at = ? WHERE verification_id = ?',
            [$decision, $remarks ?: null, $admin['user_id'], now(), $v['verification_id']]);
        notify((int)$v['user_id'], null, 'verification', $decision === 'approved'
            ? 'You are now Barangay Verified! You can start bidding on tasks.'
            : 'Your verification was rejected' . ($remarks ? ": $remarks" : '.') . ' You may submit again.');
        out(['ok' => true]);

    case 'admin_user_toggle':
        $admin = need_role('admin');
        $id = int_in('id');
        if ($id === $admin['user_id']) fail('You cannot deactivate your own account.');
        q('UPDATE users SET is_active = 1 - is_active WHERE user_id = ?', [$id]);
        out(['ok' => true]);

    default:
        fail('Unknown action.', 404);
    }
} catch (Throwable $e) {
    try { if (db()->inTransaction()) db()->rollBack(); } catch (Throwable) {}
    error_log('TaskKo error: ' . $e->getMessage());
    // A business rule enforced by a database trigger: show the rule text, not the raw SQL error.
    if ($e instanceof PDOException && preg_match('/TaskKo rule: (.+?)\s*$/s', $e->getMessage(), $m)) fail($m[1], 409);
    if ($e instanceof PDOException && stripos($e->getMessage(), 'constraint') !== false) fail('The database rejected this change because it breaks a data rule.', 409);
    fail(($e instanceof PDOException ? 'Database error: ' : 'Server error: ') . $e->getMessage(), 500);
}
