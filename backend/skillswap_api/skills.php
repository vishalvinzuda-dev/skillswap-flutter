<?php
declare(strict_types=1);

require_once __DIR__ . '/config/database.php';
handleCors();

$pdo = getDb();
$method = $_SERVER['REQUEST_METHOD'];
$action = $_GET['action'] ?? '';

if ($method === 'POST' && $action === 'toggle_bookmark') {
    $body = readJsonBody();
    $userId = (int)($body['user_id'] ?? 0);
    $skillName = trim((string)($body['skill_name'] ?? ''));
    $skillId = isset($body['skill_id']) ? (int)$body['skill_id'] : null;

    if ($userId <= 0 || $skillName === '') {
        sendError('user_id and skill_name are required', 422);
    }

    $check = $pdo->prepare('SELECT id FROM user_skills WHERE user_id = ? AND skill_name = ? AND relation_type = "bookmark" LIMIT 1');
    $check->execute([$userId, $skillName]);
    $existing = $check->fetch();

    if ($existing) {
        $pdo->prepare('DELETE FROM user_skills WHERE id = ?')->execute([(int)$existing['id']]);
        sendJson(['bookmarked' => false, 'skill_name' => $skillName]);
    } else {
        $pdo->prepare('INSERT INTO user_skills (user_id, skill_id, skill_name, relation_type) VALUES (?, ?, ?, "bookmark")')
            ->execute([$userId, $skillId, $skillName]);
        sendJson(['bookmarked' => true, 'skill_name' => $skillName]);
    }
}

if ($method === 'POST' && $action === 'add_user_skill') {
    $body = readJsonBody();
    $userId = (int)($body['user_id'] ?? 0);
    $skillName = trim((string)($body['skill_name'] ?? ''));
    $relationType = (string)($body['relation_type'] ?? 'learn');
    if ($userId <= 0 || $skillName === '' || !in_array($relationType, ['offer', 'learn', 'bookmark'], true)) {
        sendError('Invalid user skill payload', 422);
    }

    $find = $pdo->prepare('SELECT id FROM skills WHERE LOWER(title) = LOWER(?) LIMIT 1');
    $find->execute([$skillName]);
    $sk = $find->fetch();
    $pdo->prepare('INSERT IGNORE INTO user_skills (user_id, skill_id, skill_name, relation_type) VALUES (?, ?, ?, ?)')
        ->execute([$userId, $sk ? (int)$sk['id'] : null, $skillName, $relationType]);
    sendJson(['added' => true, 'skill_name' => $skillName, 'relation_type' => $relationType]);
}

if ($method === 'DELETE' && $action === 'remove_user_skill') {
    $userId = (int)($_GET['user_id'] ?? 0);
    $skillName = trim((string)($_GET['skill_name'] ?? ''));
    $relationType = (string)($_GET['relation_type'] ?? 'learn');
    if ($userId <= 0 || $skillName === '') {
        sendError('user_id and skill_name are required', 422);
    }
    $pdo->prepare('DELETE FROM user_skills WHERE user_id = ? AND skill_name = ? AND relation_type = ?')
        ->execute([$userId, $skillName, $relationType]);
    sendJson(['removed' => true]);
}

switch ($method) {
    case 'GET':
        $userId = (int)($_GET['user_id'] ?? 0);
        $where = ['1=1'];
        $params = [];

        if (!empty($_GET['status']) && $_GET['status'] !== 'All') {
            $where[] = 's.approval_status = ?';
            $params[] = (string)$_GET['status'];
        }
        if (!empty($_GET['category_id'])) {
            $where[] = 's.category_id = ?';
            $params[] = (int)$_GET['category_id'];
        }
        if (!empty($_GET['category_name'])) {
            $catName = trim((string)$_GET['category_name']);
            $catName = preg_replace('/\s+Skills$/i', '', $catName) ?? $catName;
            $where[] = '(c.name LIKE ? OR s.tag_label LIKE ?)';
            $like = '%' . $catName . '%';
            array_push($params, $like, $like);
        }
        if (!empty($_GET['featured_only'])) {
            $where[] = 's.is_featured = 1';
        }
        if (!empty($_GET['q'])) {
            $q = '%' . trim((string)$_GET['q']) . '%';
            $where[] = '(s.title LIKE ? OR s.description LIKE ? OR s.tag_label LIKE ? OR c.name LIKE ?)';
            array_push($params, $q, $q, $q, $q);
        }

        $sql = 'SELECT s.*, c.name AS category_name, u.name AS requester_name
                FROM skills s
                JOIN categories c ON c.id = s.category_id
                LEFT JOIN users u ON u.id = s.requested_by_user_id
                WHERE ' . implode(' AND ', $where) . '
                ORDER BY s.is_featured DESC, s.id DESC';

        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $rows = $stmt->fetchAll();

        $bookmarkedSet = [];
        if ($userId > 0) {
            $bmStmt = $pdo->prepare('SELECT skill_name FROM user_skills WHERE user_id = ? AND relation_type = "bookmark"');
            $bmStmt->execute([$userId]);
            foreach ($bmStmt->fetchAll() as $bm) {
                $bookmarkedSet[strtolower($bm['skill_name'])] = true;
            }
        }

        $result = array_map(static function (array $row) use ($bookmarkedSet): array {
            $row['id'] = (int)$row['id'];
            $row['category_id'] = (int)$row['category_id'];
            $row['requested_by_user_id'] = $row['requested_by_user_id'] !== null ? (int)$row['requested_by_user_id'] : null;
            $row['is_featured'] = (bool)$row['is_featured'];
            $row['is_bookmarked'] = isset($bookmarkedSet[strtolower($row['title'])]);
            return $row;
        }, $rows);

        sendJson($result);
        break;

    case 'POST':
        $body = readJsonBody();
        $title = trim((string)($body['title'] ?? ''));
        $categoryId = (int)($body['category_id'] ?? 1);
        $description = trim((string)($body['description'] ?? ''));
        $level = (string)($body['level'] ?? 'Intermediate');
        $sessionsFormat = trim((string)($body['sessions_format'] ?? '3 Sessions • 1 hr each'));
        $iconKey = trim((string)($body['icon_key'] ?? 'star'));
        $tagLabel = strtoupper(trim((string)($body['tag_label'] ?? 'GENERAL')));
        $tagBgHex = trim((string)($body['tag_bg_hex'] ?? '#EEF2FF'));
        $tagTextHex = trim((string)($body['tag_text_hex'] ?? '#4F46E5'));
        $requesterId = isset($body['requested_by_user_id']) ? (int)$body['requested_by_user_id'] : null;
        $approvalStatus = (string)($body['approval_status'] ?? 'Pending');
        $isFeatured = !empty($body['is_featured']) ? 1 : 0;

        if ($title === '') {
            sendError('Skill title is required', 422);
        }
        if (!in_array($level, ['Beginner', 'Intermediate', 'Advanced', 'All Levels'], true)) {
            $level = 'Intermediate';
        }
        if (!in_array($approvalStatus, ['Pending', 'Approved', 'Rejected'], true)) {
            $approvalStatus = 'Pending';
        }

        $uid = generateUid('sk');
        $ins = $pdo->prepare(
            'INSERT INTO skills (uid, category_id, title, description, level, sessions_format, icon_key, tag_label, tag_bg_hex, tag_text_hex, requested_by_user_id, approval_status, is_featured)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)'
        );
        $ins->execute([
            $uid, $categoryId, $title, $description, $level, $sessionsFormat,
            $iconKey, $tagLabel, $tagBgHex, $tagTextHex, $requesterId, $approvalStatus, $isFeatured
        ]);
        $newId = (int)$pdo->lastInsertId();

        logActivity($pdo, $requesterId, 'skill', "Skill '$title' submitted", "Status: $approvalStatus", $description);

        $stmt = $pdo->prepare(
            'SELECT s.*, c.name AS category_name, u.name AS requester_name
             FROM skills s JOIN categories c ON c.id = s.category_id
             LEFT JOIN users u ON u.id = s.requested_by_user_id WHERE s.id = ?'
        );
        $stmt->execute([$newId]);
        $row = $stmt->fetch();
        $row['id'] = (int)$row['id'];
        $row['category_id'] = (int)$row['category_id'];
        $row['is_featured'] = (bool)$row['is_featured'];
        $row['is_bookmarked'] = false;
        sendJson($row, 201);
        break;

    case 'PUT':
    case 'PATCH':
        $body = readJsonBody();
        $id = (int)($body['id'] ?? $_GET['id'] ?? 0);
        if ($id <= 0) {
            sendError('Skill id is required', 422);
        }

        $stmt = $pdo->prepare('SELECT * FROM skills WHERE id = ? LIMIT 1');
        $stmt->execute([$id]);
        $existing = $stmt->fetch();
        if (!$existing) {
            sendError('Skill not found', 404);
        }

        $fields = [];
        $params = [];
        foreach (['title', 'description', 'level', 'sessions_format', 'icon_key', 'tag_label', 'tag_bg_hex', 'tag_text_hex', 'approval_status'] as $col) {
            if (array_key_exists($col, $body)) {
                $fields[] = "$col = ?";
                $params[] = trim((string)$body[$col]);
            }
        }
        if (array_key_exists('category_id', $body)) {
            $fields[] = 'category_id = ?';
            $params[] = (int)$body['category_id'];
        }
        if (array_key_exists('is_featured', $body)) {
            $fields[] = 'is_featured = ?';
            $params[] = $body['is_featured'] ? 1 : 0;
        }

        if (!empty($fields)) {
            $params[] = $id;
            $pdo->prepare('UPDATE skills SET ' . implode(', ', $fields) . ' WHERE id = ?')->execute($params);
        }

        if (isset($body['approval_status']) && $body['approval_status'] !== $existing['approval_status']) {
            $st = $body['approval_status'];
            logActivity(
                $pdo,
                $existing['requested_by_user_id'] ? (int)$existing['requested_by_user_id'] : null,
                'skill',
                "Skill '{$existing['title']}' $st",
                "Moderation status changed from {$existing['approval_status']} to $st"
            );
        }

        $stmt = $pdo->prepare(
            'SELECT s.*, c.name AS category_name, u.name AS requester_name
             FROM skills s JOIN categories c ON c.id = s.category_id
             LEFT JOIN users u ON u.id = s.requested_by_user_id WHERE s.id = ?'
        );
        $stmt->execute([$id]);
        $row = $stmt->fetch();
        $row['id'] = (int)$row['id'];
        $row['category_id'] = (int)$row['category_id'];
        $row['is_featured'] = (bool)$row['is_featured'];
        $row['is_bookmarked'] = false;
        sendJson($row);
        break;

    case 'DELETE':
        $id = (int)($_GET['id'] ?? readJsonBody()['id'] ?? 0);
        if ($id <= 0) {
            sendError('Skill id is required', 422);
        }
        $stmt = $pdo->prepare('SELECT title FROM skills WHERE id = ? LIMIT 1');
        $stmt->execute([$id]);
        $skill = $stmt->fetch();
        if (!$skill) {
            sendError('Skill not found', 404);
        }
        $pdo->prepare('DELETE FROM skills WHERE id = ?')->execute([$id]);
        logActivity($pdo, null, 'skill', "Skill '{$skill['title']}' deleted", 'Removed by administrator');
        sendJson(['deleted' => true, 'id' => $id]);
        break;

    default:
        sendError('Method not allowed', 405);
}
