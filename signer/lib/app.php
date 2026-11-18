<?php
// keys.space-command.ca: the beta signup and its admin calls.
// Lives outside the web root (~/keys-signer/lib); public/index.php routes here.
// Design: docs/design/licensing/proposal.md › Beta signups.

declare(strict_types=1);

const SIGNER_ROOT = __DIR__ . '/..';
const PAGE = 'https://space-command.ca/pricing/';

// Bruce's spam measures (2026-10-28), with no CAPTCHA and no cookies.
const MIN_FILL_MS = 3000;          // a form sent back sooner is a bot
const SIGNUPS_PER_IP_HOUR = 3;     // counted by a keyed hash of the IP
const IP_HASH_KEEP_SECONDS = 86400;

const KEEPS = ['tasks', 'notes', 'hugo', 'docs', 'none'];
const PROJECTS = ['1-5', '6-20', '20+'];
const EDITORS = ['vscode', 'obsidian', 'other'];

function secrets(): array {
    static $s = null;
    if ($s === null) {
        $s = require SIGNER_ROOT . '/secrets.php';
    }
    return $s;
}

function db(): PDO {
    static $db = null;
    if ($db !== null) return $db;
    $db = new PDO('sqlite:' . SIGNER_ROOT . '/data/signer.sqlite');
    $db->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
    $db->exec('PRAGMA journal_mode = WAL');
    $db->exec('PRAGMA busy_timeout = 3000');
    $db->exec('CREATE TABLE IF NOT EXISTS signups (
        id INTEGER PRIMARY KEY,
        created TEXT NOT NULL,
        email_hash TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        email TEXT NOT NULL,
        keeps TEXT NOT NULL,
        projects TEXT NOT NULL,
        editors TEXT NOT NULL,
        note TEXT NOT NULL)');
    // Declined addresses, kept only as a keyed hash, so they can be turned away later.
    $db->exec('CREATE TABLE IF NOT EXISTS declined (email_hash TEXT PRIMARY KEY, at TEXT NOT NULL)');
    // Signup attempts by a keyed hash of the IP, dropped after a day.
    $db->exec('CREATE TABLE IF NOT EXISTS hits (ip_hash TEXT NOT NULL, at INTEGER NOT NULL)');
    return $db;
}

/// A keyed hash: can't be turned back, or matched against a list, without the secret.
function fingerprint(string $value): string {
    return hash_hmac('sha256', $value, secrets()['hash_key']);
}

function email_hash(string $email): string {
    return fingerprint('email:' . strtolower(trim($email)));
}

function back(string $result): never {
    header('Location: ' . PAGE . '?beta=' . $result . '#beta', true, 303);
    exit;
}

function clean_text(string $s, int $max): ?string {
    $s = trim(preg_replace('/[\x00-\x1F\x7F]+/u', ' ', $s) ?? '');
    if (mb_strlen($s) > $max) return null;
    return $s;
}

function picks(mixed $value, array $allowed): array {
    if (!is_array($value)) return [];
    return array_values(array_intersect($allowed, array_map('strval', $value)));
}

function signup(): never {
    // 1. The trap: thank the sender, store nothing.
    if (trim((string)($_POST['website'] ?? '')) !== '') back('thanks');

    // 2. The time check. No time at all means the page's script didn't run: ask again.
    // Too fast is a bot: thank it quietly.
    $t = $_POST['t'] ?? '';
    if (!is_string($t) || !ctype_digit($t)) back('check');
    if (microtime(true) * 1000 - (float)$t < MIN_FILL_MS) back('thanks');

    $name = clean_text((string)($_POST['name'] ?? ''), 100);
    $email = trim((string)($_POST['email'] ?? ''));
    $note = clean_text((string)($_POST['use'] ?? ''), 1000);
    if ($name === null || $name === '' || $note === null
        || strlen($email) > 254 || filter_var($email, FILTER_VALIDATE_EMAIL) === false) {
        back('check');
    }

    $db = db();
    // 3. The rate limit, by a keyed hash of the IP.
    $now = time();
    $db->prepare('DELETE FROM hits WHERE at < ?')->execute([$now - IP_HASH_KEEP_SECONDS]);
    $ip = fingerprint('ip:' . ($_SERVER['REMOTE_ADDR'] ?? ''));
    $count = $db->prepare('SELECT COUNT(*) FROM hits WHERE ip_hash = ? AND at >= ?');
    $count->execute([$ip, $now - 3600]);
    if ((int)$count->fetchColumn() >= SIGNUPS_PER_IP_HOUR) back('error');
    $db->prepare('INSERT INTO hits (ip_hash, at) VALUES (?, ?)')->execute([$ip, $now]);

    // A declined or repeat address gets the same thanks, and nothing is stored.
    $hash = email_hash($email);
    $declined = $db->prepare('SELECT 1 FROM declined WHERE email_hash = ?');
    $declined->execute([$hash]);
    if ($declined->fetchColumn()) back('thanks');

    $insert = $db->prepare('INSERT OR IGNORE INTO signups
        (created, email_hash, name, email, keeps, projects, editors, note)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)');
    $insert->execute([
        gmdate('c'), $hash, $name, $email,
        implode(',', picks($_POST['keeps'] ?? [], KEEPS)),
        in_array($_POST['projects'] ?? '', PROJECTS, true) ? $_POST['projects'] : '',
        implode(',', picks($_POST['editors'] ?? [], EDITORS)),
        $note,
    ]);
    if ($insert->rowCount() === 1) notify_new_signup();
    back('thanks');
}

/// Tells Bruce a signup is waiting. Only a count: his mailbox is another
/// company's service, and the page promises signups never go there.
function notify_new_signup(): void {
    $waiting = (int)db()->query('SELECT COUNT(*) FROM signups')->fetchColumn();
    $from = secrets()['mail_from'];
    $subject = 'New beta signup (' . $waiting . ' waiting)';
    $body = "Run `sc-licence signups` to see them, or GET https://keys.space-command.ca/admin/signups.\r\n";
    $headers = 'From: Space Command signups <' . $from . ">\r\nContent-Type: text/plain; charset=UTF-8";
    if (!mail($from, $subject, $body, $headers, '-f' . $from)) {
        error_log('signer: the new-signup notice was refused by the mail server; the signup is kept');
    }
}

// The admin calls, for sc-licence on Bruce's Mac. A custom header, since
// DreamHost's PHP doesn't always pass Authorization through.
function admin_check(): void {
    $token = $_SERVER['HTTP_X_SIGNER_TOKEN'] ?? '';
    if (!is_string($token) || !hash_equals(secrets()['admin_token'], $token)) {
        json(['error' => 'not allowed'], 403);
    }
}

function json(array $body, int $status = 200): never {
    http_response_code($status);
    header('Content-Type: application/json; charset=utf-8');
    header('Cache-Control: no-store');
    echo json_encode($body, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_PRETTY_PRINT), "\n";
    exit;
}

function signup_row(int $id): array {
    $q = db()->prepare('SELECT * FROM signups WHERE id = ?');
    $q->execute([$id]);
    $row = $q->fetch(PDO::FETCH_ASSOC);
    if (!$row) json(['error' => 'no such signup'], 404);
    return $row;
}

function public_row(array $r): array {
    return [
        'id' => (int)$r['id'], 'created' => $r['created'], 'name' => $r['name'], 'email' => $r['email'],
        'keeps' => $r['keeps'] === '' ? [] : explode(',', $r['keeps']),
        'projects' => $r['projects'],
        'editors' => $r['editors'] === '' ? [] : explode(',', $r['editors']),
        'note' => $r['note'],
    ];
}

function delete_signup(int $id): void {
    db()->prepare('DELETE FROM signups WHERE id = ?')->execute([$id]);
}

/// Emails a beta key to a signup, then deletes the signup: never before the send, never kept after.
function send_key(int $id): never {
    $row = signup_row($id);
    $key = trim((string)($_POST['key'] ?? ''));
    if (!preg_match('/^SPACECOMMAND-1-[A-Za-z0-9_-]+$/', $key)) json(['error' => 'no key'], 400);

    $s = secrets();
    $lines = [
        'Hi ' . $row['name'] . ',',
        '',
        'Thanks for joining the Space Command beta. Click this link on your Mac to add your key:',
        '',
        'spacecommand://licence?key=' . $key,
        '',
        'Or copy this key into Space Command › Settings › Licence:',
        '',
        $key,
        '',
    ];
    if (!empty($s['beta_download_url'])) {
        array_push($lines, 'Download the beta: ' . $s['beta_download_url'], '');
    }
    array_push($lines,
        'Your key lasts a year from today, or until Space Command 2.0 comes out, whichever is first. Without it, the beta still works on one project.',
        'Each beta build runs for 90 days, and offers you the next one before it ends.',
        '',
        'Found a bug, or have an idea? Write to ' . $s['mail_from'] . ' (or just reply to this email).',
    );
    if (!empty($s['discord_url'])) {
        array_push($lines, 'Testers also talk on Discord: ' . $s['discord_url']);
    }
    array_push($lines,
        '',
        'This is the only email you’ll get from the signup.',
        '',
        '— Bruce');

    $from = $s['mail_from'];
    $headers = implode("\r\n", [
        'From: Space Command <' . $from . '>',
        'Reply-To: ' . $from,
        'MIME-Version: 1.0',
        'Content-Type: text/plain; charset=UTF-8',
        'Content-Transfer-Encoding: 8bit',
    ]);
    $subject = mb_encode_mimeheader('Your Space Command beta key', 'UTF-8');
    if (!mail($row['email'], $subject, implode("\r\n", $lines), $headers, '-f' . $from)) {
        json(['error' => 'the mail server refused it; the signup is kept'], 502);
    }
    delete_signup($id);
    json(['sent' => true, 'id' => $id]);
}

function route(): never {
    $path = rtrim(parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) ?: '/', '/');
    $method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
    try {
        if ($path === '/beta/signup') {
            if ($method !== 'POST') { header('Location: ' . PAGE . '#beta', true, 303); exit; }
            // Paused (the user, 2026-10-28): signer/deploy.sh pause|open makes or removes the flag.
            if (file_exists(SIGNER_ROOT . '/paused')) {
                http_response_code(503);
                header('Retry-After: 86400');
                header('Content-Type: text/plain; charset=utf-8');
                echo "Beta signups are paused. They open again soon.\n";
                exit;
            }
            signup();
        }
        if (str_starts_with($path, '/admin/')) {
            admin_check();
            if ($path === '/admin/signups' && $method === 'GET') {
                $rows = db()->query('SELECT * FROM signups ORDER BY id')->fetchAll(PDO::FETCH_ASSOC);
                json(['signups' => array_map('public_row', $rows)]);
            }
            if (preg_match('#^/admin/signups/(\d+)/(send|decline|done)$#', $path, $m) && $method === 'POST') {
                $id = (int)$m[1];
                if ($m[2] === 'send') send_key($id);
                $row = signup_row($id);
                if ($m[2] === 'decline') {
                    // Deleted at once; only a keyed hash stays, to turn the address away later.
                    db()->prepare('INSERT OR IGNORE INTO declined (email_hash, at) VALUES (?, ?)')
                        ->execute([$row['email_hash'], gmdate('c')]);
                }
                delete_signup($id);
                json([$m[2] === 'decline' ? 'declined' : 'done' => true, 'id' => $id]);
            }
            json(['error' => 'not found'], 404);
        }
        http_response_code(404);
        header('Content-Type: text/plain; charset=utf-8');
        echo "Nothing here. Space Command lives at https://space-command.ca/\n";
        exit;
    } catch (Throwable $e) {
        error_log('signer: ' . $e->getMessage());
        if ($path === '/beta/signup') back('error');
        json(['error' => 'server error'], 500);
    }
}
