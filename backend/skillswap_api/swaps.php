<?php
declare(strict_types=1);

require_once __DIR__ . '/config/database.php';
handleCors();

$pdo = getDb();
$method = $_SERVER['REQUEST_METHOD'];

function fetchSwapById(PDO $pdo, int $id): ?array
{
    $sql = 'SELECT sr.*,
                   s.name AS sender_name, s.title AS sender_title, s.rating AS sender_rating, s.avatar_color AS sender_avatar_color,
                   r.name AS recipient_name, r.title AS recipient_title, r.rating AS recipient_rating, r.avatar_color AS recipient_avatar_color
            FROM swap_requests sr
            JOIN users s ON s.id = sr.sender_id
            JOIN users r ON r.id = sr.recipient_id
            WHERE sr.id = ? LIMIT 1';
    $stmt = $pdo->prepare($sql);
    $stmt->execute([$id]);
    $row = $stmt->fetch();
    if (!$row) {
        return null;
    }
    $row['id'] = (int)$row['id'];
    $row['sender_id'] = (int)$row['sender_id'];
    $row['recipient_id'] = (int)$row['recipient_id'];
    $row['sender_rating'] = (float)$row['sender_rating'];
    $row['recipient_rating'] = (float)$row['recipient_rating'];
    return $row;
}

switch ($method) {
    case 'GET':
        $userId = (int)($_GET['user_id'] ?? 0);
        $direction = $_GET['direction'] ?? 'all';
        $status = $_GET['status'] ?? 'All';
        $all = !empty($_GET['all']);

        $where = ['1=1'];
        $params = [];

        if (!$all && $userId > 0) {
            if ($direction === 'incoming') {
                $where[] = 'sr.recipient_id = ?';
                $params[] = $userId;
            } elseif ($direction === 'outgoing') {
                $where[] = 'sr.sender_id = ?';
                $params[] = $userId;
            } else {
                $where[] = '(sr.sender_id = ? OR sr.recipient_id = ?)';
                array_push($params, $userId, $userId);
            }
        }

        if ($status !== 'All' && $status !== '') {
            $where[] = 'sr.status = ?';
            $params[] = $status;
        }

        $sql = 'SELECT sr.*,
                       s.name AS sender_name, s.title AS sender_title, s.rating AS sender_rating, s.avatar_color AS sender_avatar_color,
                       r.name AS recipient_name, r.title AS recipient_title, r.rating AS recipient_rating, r.avatar_color AS recipient_avatar_color
                FROM swap_requests sr
                JOIN users s ON s.id = sr.sender_id
                JOIN users r ON r.id = sr.recipient_id
                WHERE ' . implode(' AND ', $where) . '
                ORDER BY sr.created_at DESC, sr.id DESC';

        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $rows = array_map(static function (array $row): array {
            $row['id'] = (int)$row['id'];
            $row['sender_id'] = (int)$row['sender_id'];
            $row['recipient_id'] = (int)$row['recipient_id'];
            $row['sender_rating'] = (float)$row['sender_rating'];
            $row['recipient_rating'] = (float)$row['recipient_rating'];
            return $row;
        }, $stmt->fetchAll());

        sendJson($rows);
        break;

    case 'POST':
        $body = readJsonBody();
        $senderId = (int)($body['sender_id'] ?? 0);
        $recipientId = (int)($body['recipient_id'] ?? 0);
        $offeredSkill = trim((string)($body['offered_skill'] ?? ''));
        $wantedSkill = trim((string)($body['wanted_skill'] ?? ''));
        $note = trim((string)($body['personal_note'] ?? ''));

        if ($senderId <= 0 || $recipientId <= 0 || $offeredSkill === '' || $wantedSkill === '') {
            sendError('sender_id, recipient_id, offered_skill, and wanted_skill are required', 422);
        }
        if ($senderId === $recipientId) {
            sendError('You cannot send a swap request to yourself', 422);
        }

        $uid = generateUid('swp');
        $ins = $pdo->prepare(
            'INSERT INTO swap_requests (uid, sender_id, recipient_id, offered_skill, wanted_skill, personal_note, status)
             VALUES (?, ?, ?, ?, ?, ?, "Pending")'
        );
        $ins->execute([$uid, $senderId, $recipientId, $offeredSkill, $wantedSkill, $note]);
        $newId = (int)$pdo->lastInsertId();

        $swap = fetchSwapById($pdo, $newId);
        logActivity(
            $pdo,
            $senderId,
            'swap',
            'Swap requested',
            "$offeredSkill for $wantedSkill",
            "{$swap['sender_name']} requested a swap with {$swap['recipient_name']}"
        );

        sendJson($swap, 201);
        break;

    case 'PUT':
    case 'PATCH':
        $body = readJsonBody();
        $id = (int)($body['id'] ?? $_GET['id'] ?? 0);
        if ($id <= 0) {
            sendError('Swap request id is required', 422);
        }

        $existing = fetchSwapById($pdo, $id);
        if (!$existing) {
            sendError('Swap request not found', 404);
        }

        $fields = [];
        $params = [];
        foreach (['offered_skill', 'wanted_skill', 'personal_note', 'status'] as $col) {
            if (array_key_exists($col, $body)) {
                $fields[] = "$col = ?";
                $params[] = trim((string)$body[$col]);
            }
        }

        if (!empty($fields)) {
            $params[] = $id;
            $pdo->prepare('UPDATE swap_requests SET ' . implode(', ', $fields) . ' WHERE id = ?')->execute($params);
        }

        if (isset($body['status']) && $body['status'] !== $existing['status']) {
            $newStatus = $body['status'];
            if ($newStatus === 'Completed') {
                $pdo->prepare('UPDATE users SET swaps_count = swaps_count + 1 WHERE id IN (?, ?)')
                    ->execute([$existing['sender_id'], $existing['recipient_id']]);
            }
            logActivity(
                $pdo,
                $existing['recipient_id'],
                'swap',
                "Swap $newStatus",
                "{$existing['offered_skill']} for {$existing['wanted_skill']}",
                "Swap between {$existing['sender_name']} and {$existing['recipient_name']} marked as $newStatus"
            );
        }

        sendJson(fetchSwapById($pdo, $id));
        break;

    case 'DELETE':
        $id = (int)($_GET['id'] ?? readJsonBody()['id'] ?? 0);
        if ($id <= 0) {
            sendError('Swap request id is required', 422);
        }
        $existing = fetchSwapById($pdo, $id);
        if (!$existing) {
            sendError('Swap request not found', 404);
        }
        $pdo->prepare('DELETE FROM swap_requests WHERE id = ?')->execute([$id]);
        logActivity($pdo, null, 'swap', 'Swap deleted', "{$existing['offered_skill']} for {$existing['wanted_skill']}");
        sendJson(['deleted' => true, 'id' => $id]);
        break;

    default:
        sendError('Method not allowed', 405);
}
