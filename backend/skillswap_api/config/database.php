<?php
declare(strict_types=1);

function handleCors(): void
{
    header('Access-Control-Allow-Origin: *');
    header('Access-Control-Allow-Methods: GET, POST, PUT, PATCH, DELETE, OPTIONS');
    header('Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With');
    header('Content-Type: application/json; charset=utf-8');

    if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
        http_response_code(204);
        exit;
    }
}

function getDb(): PDO
{
    static $pdo = null;
    if ($pdo instanceof PDO) {
        return $pdo;
    }

    $host = '127.0.0.1';
    $port = '3306';
    $db   = 'skill-swap';
    $user = 'root';
    $pass = '';

    $dsn = "mysql:host={$host};port={$port};dbname={$db};charset=utf8mb4";
    $options = [
        PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        PDO::ATTR_EMULATE_PREPARES   => false,
    ];

    try {
        $pdo = new PDO($dsn, $user, $pass, $options);
        return $pdo;
    } catch (PDOException $e) {
        sendError('Database connection failed: ' . $e->getMessage(), 500);
    }
}

function sendJson(mixed $data, int $statusCode = 200): never
{
    http_response_code($statusCode);
    echo json_encode([
        'success' => true,
        'data'    => $data,
    ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function sendError(string $message, int $statusCode = 400): never
{
    http_response_code($statusCode);
    echo json_encode([
        'success' => false,
        'error'   => $message,
    ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function readJsonBody(): array
{
    $raw = file_get_contents('php://input');
    if ($raw === false || trim($raw) === '') {
        return $_POST;
    }
    $decoded = json_decode($raw, true);
    if (!is_array($decoded)) {
        sendError('Invalid JSON payload', 400);
    }
    return $decoded;
}

function generateUid(string $prefix): string
{
    return $prefix . '_' . bin2hex(random_bytes(6));
}

function slugify(string $text): string
{
    $text = strtolower(trim($text));
    $text = preg_replace('/[^a-z0-9]+/', '-', $text) ?? '';
    return trim($text, '-') ?: 'item-' . time();
}

function logActivity(PDO $pdo, ?int $actorUserId, string $type, string $title, string $subtitle, ?string $details = null): void
{
    $stmt = $pdo->prepare(
        'INSERT INTO activity_logs (actor_user_id, activity_type, title, subtitle, details) VALUES (?, ?, ?, ?, ?)'
    );
    $stmt->execute([$actorUserId, $type, $title, $subtitle, $details]);
}

function loadUserSkillsMap(PDO $pdo, array $userIds): array
{
    if (empty($userIds)) {
        return [];
    }
    $placeholders = implode(',', array_fill(0, count($userIds), '?'));
    $stmt = $pdo->prepare(
        "SELECT user_id, skill_name, relation_type, proficiency FROM user_skills WHERE user_id IN ($placeholders) ORDER BY id ASC"
    );
    $stmt->execute($userIds);

    $map = [];
    foreach ($stmt->fetchAll() as $row) {
        $uid = (int)$row['user_id'];
        if (!isset($map[$uid])) {
            $map[$uid] = ['offer' => [], 'learn' => [], 'bookmark' => []];
        }
        $type = $row['relation_type'];
        if (isset($map[$uid][$type])) {
            $map[$uid][$type][] = $row['skill_name'];
        }
    }
    return $map;
}

function hydrateUsers(PDO $pdo, array $rows): array
{
    if (empty($rows)) {
        return [];
    }
    $ids = array_map(static fn($r) => (int)$r['id'], $rows);
    $skillsMap = loadUserSkillsMap($pdo, $ids);

    return array_map(static function (array $row) use ($skillsMap): array {
        $id = (int)$row['id'];
        unset($row['password_hash']);
        $row['id'] = $id;
        $row['is_verified'] = (bool)$row['is_verified'];
        $row['is_online'] = (bool)$row['is_online'];
        $row['rating'] = (float)$row['rating'];
        $row['swaps_count'] = (int)$row['swaps_count'];
        $row['skills_offer'] = $skillsMap[$id]['offer'] ?? [];
        $row['skills_learn'] = $skillsMap[$id]['learn'] ?? [];
        $row['bookmarked_skills'] = $skillsMap[$id]['bookmark'] ?? [];
        $row['skills_count'] = count($row['skills_offer']) + count($row['skills_learn']);
        return $row;
    }, $rows);
}

function replaceUserSkills(PDO $pdo, int $userId, string $relationType, array $skills): void
{
    $del = $pdo->prepare('DELETE FROM user_skills WHERE user_id = ? AND relation_type = ?');
    $del->execute([$userId, $relationType]);

    $findSkill = $pdo->prepare('SELECT id FROM skills WHERE LOWER(title) = LOWER(?) LIMIT 1');
    $ins = $pdo->prepare(
        'INSERT IGNORE INTO user_skills (user_id, skill_id, skill_name, relation_type) VALUES (?, ?, ?, ?)'
    );

    foreach ($skills as $skillName) {
        $clean = trim((string)$skillName);
        if ($clean === '') {
            continue;
        }
        $findSkill->execute([$clean]);
        $skillRow = $findSkill->fetch();
        $skillId = $skillRow ? (int)$skillRow['id'] : null;
        $ins->execute([$userId, $skillId, $clean, $relationType]);
    }
}
