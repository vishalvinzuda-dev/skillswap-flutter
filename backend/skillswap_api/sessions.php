<?php
declare(strict_types=1);

require_once __DIR__ . '/config/database.php';
handleCors();

$pdo = getDb();
$method = $_SERVER['REQUEST_METHOD'];
$action = $_GET['action'] ?? '';

if ($method === 'POST' && $action === 'send_message') {
    $body = readJsonBody();
    $sessionId = (int)($body['session_id'] ?? 0);
    $senderUserId = (int)($body['sender_user_id'] ?? 0);
    $message = trim((string)($body['message'] ?? ''));

    if ($sessionId <= 0 || $senderUserId <= 0 || $message === '') {
        sendError('session_id, sender_user_id, and message are required', 422);
    }

    $ins = $pdo->prepare('INSERT INTO session_messages (session_id, sender_user_id, message) VALUES (?, ?, ?)');
    $ins->execute([$sessionId, $senderUserId, $message]);
    $msgId = (int)$pdo->lastInsertId();

    $stmt = $pdo->prepare(
        'SELECT sm.*, u.name AS sender_name FROM session_messages sm JOIN users u ON u.id = sm.sender_user_id WHERE sm.id = ?'
    );
    $stmt->execute([$msgId]);
    $row = $stmt->fetch();
    $row['id'] = (int)$row['id'];
    $row['session_id'] = (int)$row['session_id'];
    $row['sender_user_id'] = (int)$row['sender_user_id'];
    sendJson($row, 201);
}

function fetchSessionById(PDO $pdo, int $id): ?array
{
    $sql = 'SELECT ses.*,
                   h.name AS host_name, h.title AS host_title, h.avatar_color AS host_avatar_color,
                   g.name AS guest_name, g.title AS guest_title, g.avatar_color AS guest_avatar_color
            FROM sessions ses
            JOIN users h ON h.id = ses.host_user_id
            JOIN users g ON g.id = ses.guest_user_id
            WHERE ses.id = ? LIMIT 1';
    $stmt = $pdo->prepare($sql);
    $stmt->execute([$id]);
    $row = $stmt->fetch();
    if (!$row) {
        return null;
    }
    $row['id'] = (int)$row['id'];
    $row['swap_request_id'] = $row['swap_request_id'] !== null ? (int)$row['swap_request_id'] : null;
    $row['host_user_id'] = (int)$row['host_user_id'];
    $row['guest_user_id'] = (int)$row['guest_user_id'];
    $row['duration_minutes'] = (int)$row['duration_minutes'];
    return $row;
}

switch ($method) {
    case 'GET':
        $sessionId = (int)($_GET['session_id'] ?? 0);
        if ($sessionId > 0) {
            $session = fetchSessionById($pdo, $sessionId);
            if (!$session) {
                sendError('Session not found', 404);
            }
            $msgStmt = $pdo->prepare(
                'SELECT sm.*, u.name AS sender_name FROM session_messages sm
                 JOIN users u ON u.id = sm.sender_user_id
                 WHERE sm.session_id = ? ORDER BY sm.created_at ASC, sm.id ASC'
            );
            $msgStmt->execute([$sessionId]);
            $session['messages'] = $msgStmt->fetchAll();
            sendJson($session);
        }

        $userId = (int)($_GET['user_id'] ?? 0);
        $all = !empty($_GET['all']);
        $status = $_GET['status'] ?? 'All';
        $month = trim((string)($_GET['month'] ?? ''));

        $where = ['1=1'];
        $params = [];

        if (!$all && $userId > 0) {
            $where[] = '(ses.host_user_id = ? OR ses.guest_user_id = ?)';
            array_push($params, $userId, $userId);
        }
        if ($status !== 'All' && $status !== '') {
            $where[] = 'ses.status = ?';
            $params[] = $status;
        }
        if ($month !== '') {
            $where[] = 'DATE_FORMAT(ses.session_date, "%Y-%m") = ?';
            $params[] = $month;
        }

        $sql = 'SELECT ses.*,
                       h.name AS host_name, h.title AS host_title, h.avatar_color AS host_avatar_color,
                       g.name AS guest_name, g.title AS guest_title, g.avatar_color AS guest_avatar_color
                FROM sessions ses
                JOIN users h ON h.id = ses.host_user_id
                JOIN users g ON g.id = ses.guest_user_id
                WHERE ' . implode(' AND ', $where) . '
                ORDER BY ses.session_date ASC, ses.id ASC';

        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $rows = array_map(static function (array $row): array {
            $row['id'] = (int)$row['id'];
            $row['swap_request_id'] = $row['swap_request_id'] !== null ? (int)$row['swap_request_id'] : null;
            $row['host_user_id'] = (int)$row['host_user_id'];
            $row['guest_user_id'] = (int)$row['guest_user_id'];
            $row['duration_minutes'] = (int)$row['duration_minutes'];
            return $row;
        }, $stmt->fetchAll());

        sendJson($rows);
        break;

    case 'POST':
        $body = readJsonBody();
        $hostId = (int)($body['host_user_id'] ?? 0);
        $guestId = (int)($body['guest_user_id'] ?? 0);
        $swapRequestId = isset($body['swap_request_id']) ? (int)$body['swap_request_id'] : null;
        $title = trim((string)($body['title'] ?? ''));
        $sessionDate = trim((string)($body['session_date'] ?? date('Y-m-d')));
        $startTime = trim((string)($body['start_time'] ?? '10:00 AM'));
        $timeRange = trim((string)($body['time_range'] ?? '10:00 AM - 11:30 AM'));
        $durationMinutes = (int)($body['duration_minutes'] ?? 90);
        $platform = trim((string)($body['platform'] ?? 'Zoom'));
        $status = (string)($body['status'] ?? 'Confirmed');
        $colorHex = trim((string)($body['highlight_color_hex'] ?? '#7555F6'));
        $notes = trim((string)($body['notes'] ?? ''));

        if ($hostId <= 0 || $guestId <= 0 || $title === '') {
            sendError('host_user_id, guest_user_id, and title are required', 422);
        }

        $uid = generateUid('ses');
        $ins = $pdo->prepare(
            'INSERT INTO sessions (uid, swap_request_id, host_user_id, guest_user_id, title, session_date, start_time, time_range, duration_minutes, platform, status, highlight_color_hex, notes)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)'
        );
        $ins->execute([
            $uid, $swapRequestId, $hostId, $guestId, $title, $sessionDate,
            $startTime, $timeRange, $durationMinutes, $platform, $status, $colorHex, $notes
        ]);
        $newId = (int)$pdo->lastInsertId();

        logActivity($pdo, $hostId, 'swap', 'Session scheduled', "$title on $sessionDate ($startTime)", "Platform: $platform");
        sendJson(fetchSessionById($pdo, $newId), 201);
        break;

    case 'PUT':
    case 'PATCH':
        $body = readJsonBody();
        $id = (int)($body['id'] ?? $_GET['id'] ?? 0);
        if ($id <= 0) {
            sendError('Session id is required', 422);
        }
        $existing = fetchSessionById($pdo, $id);
        if (!$existing) {
            sendError('Session not found', 404);
        }

        $fields = [];
        $params = [];
        foreach (['title', 'session_date', 'start_time', 'time_range', 'platform', 'status', 'highlight_color_hex', 'notes'] as $col) {
            if (array_key_exists($col, $body)) {
                $fields[] = "$col = ?";
                $params[] = trim((string)$body[$col]);
            }
        }
        if (array_key_exists('duration_minutes', $body)) {
            $fields[] = 'duration_minutes = ?';
            $params[] = (int)$body['duration_minutes'];
        }

        if (!empty($fields)) {
            $params[] = $id;
            $pdo->prepare('UPDATE sessions SET ' . implode(', ', $fields) . ' WHERE id = ?')->execute($params);
        }

        if (isset($body['status']) && $body['status'] !== $existing['status']) {
            logActivity(
                $pdo,
                $existing['host_user_id'],
                'swap',
                "Session {$body['status']}",
                "{$existing['title']} marked as {$body['status']}"
            );
        } elseif (isset($body['session_date']) || isset($body['start_time'])) {
            logActivity(
                $pdo,
                $existing['host_user_id'],
                'swap',
                'Session rescheduled',
                "{$existing['title']} moved to " . ($body['session_date'] ?? $existing['session_date']) . ' at ' . ($body['start_time'] ?? $existing['start_time'])
            );
        }

        sendJson(fetchSessionById($pdo, $id));
        break;

    case 'DELETE':
        $id = (int)($_GET['id'] ?? readJsonBody()['id'] ?? 0);
        if ($id <= 0) {
            sendError('Session id is required', 422);
        }
        $existing = fetchSessionById($pdo, $id);
        if (!$existing) {
            sendError('Session not found', 404);
        }
        $pdo->prepare('DELETE FROM sessions WHERE id = ?')->execute([$id]);
        logActivity($pdo, null, 'swap', 'Session deleted', "{$existing['title']} removed");
        sendJson(['deleted' => true, 'id' => $id]);
        break;

    default:
        sendError('Method not allowed', 405);
}
