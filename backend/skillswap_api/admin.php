<?php
declare(strict_types=1);

require_once __DIR__ . '/config/database.php';
handleCors();

$pdo = getDb();
$method = $_SERVER['REQUEST_METHOD'];
$action = $_GET['action'] ?? 'dashboard';

function getSettingsMap(PDO $pdo): array
{
    $rows = $pdo->query('SELECT setting_key, setting_value FROM platform_settings')->fetchAll();
    $map = [];
    foreach ($rows as $row) {
        $map[$row['setting_key']] = $row['setting_value'];
    }
    return [
        'maintenance_mode'   => ($map['maintenance_mode'] ?? 'false') === 'true',
        'push_notifications' => ($map['push_notifications'] ?? 'true') === 'true',
        'email_alerts'       => ($map['email_alerts'] ?? 'false') === 'true',
        'admin_email'        => $map['admin_email'] ?? 'john@skillswap.com',
    ];
}

if ($action === 'dashboard' && $method === 'GET') {
    $totalUsers = (int)$pdo->query("SELECT COUNT(*) FROM users WHERE role != 'Admin'")->fetchColumn();
    $activeSwaps = (int)$pdo->query("SELECT COUNT(*) FROM swap_requests WHERE status IN ('Pending', 'Accepted')")->fetchColumn();
    $totalMentors = (int)$pdo->query("SELECT COUNT(*) FROM users WHERE role IN ('Mentor', 'Senior Mentor') AND status = 'Active'")->fetchColumn();
    $newSignups = (int)$pdo->query("SELECT COUNT(*) FROM users WHERE DATE(created_at) = CURDATE() AND role != 'Admin'")->fetchColumn();
    $activeToday = (int)$pdo->query("SELECT COUNT(*) FROM users WHERE is_online = 1 AND role != 'Admin'")->fetchColumn();
    $pendingSkills = (int)$pdo->query("SELECT COUNT(*) FROM skills WHERE approval_status = 'Pending'")->fetchColumn();
    $totalCategories = (int)$pdo->query("SELECT COUNT(*) FROM categories WHERE is_active = 1")->fetchColumn();
    $totalSessions = (int)$pdo->query("SELECT COUNT(*) FROM sessions WHERE status != 'Cancelled'")->fetchColumn();

    $logsStmt = $pdo->query('SELECT * FROM activity_logs ORDER BY created_at DESC, id DESC LIMIT 10');
    $logs = $logsStmt->fetchAll();

    $annStmt = $pdo->query('SELECT * FROM announcements ORDER BY created_at DESC, id DESC LIMIT 5');
    $announcements = $annStmt->fetchAll();

    sendJson([
        'stats' => [
            'total_users'      => $totalUsers,
            'active_swaps'     => $activeSwaps,
            'total_mentors'    => $totalMentors,
            'new_signups'      => $newSignups,
            'active_today'     => $activeToday,
            'pending_skills'   => $pendingSkills,
            'total_categories' => $totalCategories,
            'total_sessions'   => $totalSessions,
        ],
        'recent_activities' => $logs,
        'announcements'     => $announcements,
        'settings'          => getSettingsMap($pdo),
    ]);
}

if ($action === 'activity_logs' && $method === 'GET') {
    $type = $_GET['type'] ?? 'All';
    if ($type !== 'All' && $type !== '') {
        $stmt = $pdo->prepare('SELECT * FROM activity_logs WHERE activity_type = ? ORDER BY created_at DESC, id DESC LIMIT 50');
        $stmt->execute([$type]);
        sendJson($stmt->fetchAll());
    } else {
        $stmt = $pdo->query('SELECT * FROM activity_logs ORDER BY created_at DESC, id DESC LIMIT 50');
        sendJson($stmt->fetchAll());
    }
}

if ($action === 'settings') {
    if ($method === 'GET') {
        sendJson(getSettingsMap($pdo));
    }
    if ($method === 'PUT' || $method === 'PATCH' || $method === 'POST') {
        $body = readJsonBody();
        $upsert = $pdo->prepare(
            'INSERT INTO platform_settings (setting_key, setting_value) VALUES (?, ?)
             ON DUPLICATE KEY UPDATE setting_value = VALUES(setting_value)'
        );
        foreach (['maintenance_mode', 'push_notifications', 'email_alerts', 'admin_email'] as $key) {
            if (array_key_exists($key, $body)) {
                $val = is_bool($body[$key]) ? ($body[$key] ? 'true' : 'false') : trim((string)$body[$key]);
                $upsert->execute([$key, $val]);
            }
        }
        logActivity($pdo, 1, 'system', 'Settings updated', 'Platform configuration updated by administrator');
        sendJson(getSettingsMap($pdo));
    }
}

if ($action === 'broadcast' && $method === 'POST') {
    $body = readJsonBody();
    $title = trim((string)($body['title'] ?? ''));
    $message = trim((string)($body['message'] ?? ''));
    $adminUserId = isset($body['admin_user_id']) ? (int)$body['admin_user_id'] : 1;

    if ($title === '') {
        sendError('Broadcast title is required', 422);
    }

    $targetCount = (int)$pdo->query("SELECT COUNT(*) FROM users WHERE status = 'Active' AND role != 'Admin'")->fetchColumn();
    $ins = $pdo->prepare('INSERT INTO announcements (admin_user_id, title, message, target_count) VALUES (?, ?, ?, ?)');
    $ins->execute([$adminUserId, $title, $message, $targetCount]);

    logActivity($pdo, $adminUserId, 'system', 'Announcement broadcasted', $title, "Sent to $targetCount active users: $message");
    sendJson([
        'id'           => (int)$pdo->lastInsertId(),
        'title'        => $title,
        'message'      => $message,
        'target_count' => $targetCount,
    ], 201);
}

sendError('Invalid admin action or method', 404);
