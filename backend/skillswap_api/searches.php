<?php
declare(strict_types=1);

require_once __DIR__ . '/config/database.php';
handleCors();

$pdo = getDb();
$method = $_SERVER['REQUEST_METHOD'];

switch ($method) {
    case 'GET':
        $userId = (int)($_GET['user_id'] ?? 0);
        if ($userId <= 0) {
            sendJson([]);
        }
        $stmt = $pdo->prepare('SELECT query_text FROM recent_searches WHERE user_id = ? ORDER BY created_at DESC, id DESC LIMIT 10');
        $stmt->execute([$userId]);
        $queries = array_map(static fn($r) => $r['query_text'], $stmt->fetchAll());
        sendJson($queries);
        break;

    case 'POST':
        $body = readJsonBody();
        $userId = (int)($body['user_id'] ?? 0);
        $queryText = trim((string)($body['query_text'] ?? ''));
        if ($userId <= 0 || $queryText === '') {
            sendError('user_id and query_text are required', 422);
        }
        $stmt = $pdo->prepare(
            'INSERT INTO recent_searches (user_id, query_text) VALUES (?, ?)
             ON DUPLICATE KEY UPDATE created_at = CURRENT_TIMESTAMP'
        );
        $stmt->execute([$userId, $queryText]);
        sendJson(['saved' => true, 'query_text' => $queryText], 201);
        break;

    case 'DELETE':
        $userId = (int)($_GET['user_id'] ?? 0);
        $queryText = trim((string)($_GET['query_text'] ?? ''));
        if ($userId <= 0) {
            sendError('user_id is required', 422);
        }
        if ($queryText !== '') {
            $pdo->prepare('DELETE FROM recent_searches WHERE user_id = ? AND query_text = ?')->execute([$userId, $queryText]);
        } else {
            $pdo->prepare('DELETE FROM recent_searches WHERE user_id = ?')->execute([$userId]);
        }
        sendJson(['deleted' => true]);
        break;

    default:
        sendError('Method not allowed', 405);
}
