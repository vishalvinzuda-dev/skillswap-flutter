<?php
declare(strict_types=1);

require_once __DIR__ . '/config/database.php';
handleCors();

$pdo = getDb();
$method = $_SERVER['REQUEST_METHOD'];
$action = $_GET['action'] ?? '';

if ($method !== 'POST') {
    sendError('Only POST is supported for auth endpoints', 405);
}

$body = readJsonBody();

switch ($action) {
    case 'login':
        $email = strtolower(trim((string)($body['email'] ?? '')));
        $password = (string)($body['password'] ?? '');
        $requireAdmin = !empty($body['require_admin']);

        if ($email === '' || $password === '') {
            sendError('Email and password are required', 422);
        }

        $stmt = $pdo->prepare('SELECT * FROM users WHERE LOWER(email) = ? LIMIT 1');
        $stmt->execute([$email]);
        $user = $stmt->fetch();

        if (!$user || !password_verify($password, (string)$user['password_hash'])) {
            sendError('Invalid email or password', 401);
        }

        if ($user['status'] === 'Suspended') {
            sendError('Your account is currently suspended. Please contact support.', 403);
        }

        if ($requireAdmin && $user['role'] !== 'Admin') {
            sendError('Administrator privileges are required for this portal.', 403);
        }

        $pdo->prepare('UPDATE users SET is_online = 1 WHERE id = ?')->execute([(int)$user['id']]);
        $user['is_online'] = 1;

        $hydrated = hydrateUsers($pdo, [$user])[0];
        sendJson([
            'user'  => $hydrated,
            'token' => base64_encode($hydrated['uid'] . ':' . time()),
        ]);
        break;

    case 'signup':
        $name = trim((string)($body['name'] ?? ''));
        $email = strtolower(trim((string)($body['email'] ?? '')));
        $password = (string)($body['password'] ?? '');
        $location = trim((string)($body['location'] ?? 'San Francisco, CA'));
        $goal = (string)($body['goal'] ?? 'both');
        $experienceLevel = (string)($body['experience_level'] ?? 'Intermediate');
        $interests = is_array($body['interests'] ?? null) ? $body['interests'] : [];

        if ($name === '' || $email === '' || strlen($password) < 6) {
            sendError('Valid name, email, and password (min 6 chars) are required', 422);
        }

        if (!in_array($goal, ['learn', 'teach', 'both'], true)) {
            $goal = 'both';
        }
        if (!in_array($experienceLevel, ['Beginner', 'Intermediate', 'Expert'], true)) {
            $experienceLevel = 'Intermediate';
        }

        $check = $pdo->prepare('SELECT id FROM users WHERE LOWER(email) = ? LIMIT 1');
        $check->execute([$email]);
        if ($check->fetch()) {
            sendError('An account with this email already exists', 409);
        }

        $uid = generateUid('usr');
        $hash = password_hash($password, PASSWORD_BCRYPT);
        $role = $goal === 'teach' ? 'Mentor' : 'Learner';
        $title = $role === 'Mentor' ? 'Community Mentor' : 'SkillSwap Learner';

        $ins = $pdo->prepare(
            'INSERT INTO users (uid, name, email, password_hash, role, title, location, goal, experience_level, status, is_verified, is_online)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, 1)'
        );
        $ins->execute([$uid, $name, $email, $hash, $role, $title, $location, $goal, $experienceLevel, 'Active']);
        $newId = (int)$pdo->lastInsertId();

        if (!empty($interests)) {
            $relationType = $goal === 'teach' ? 'offer' : 'learn';
            replaceUserSkills($pdo, $newId, $relationType, $interests);
        }

        logActivity(
            $pdo,
            $newId,
            'user',
            'New user registered',
            "$name joined the platform",
            "Registered with email $email" . ($location !== '' ? " from $location" : '')
        );

        $stmt = $pdo->prepare('SELECT * FROM users WHERE id = ?');
        $stmt->execute([$newId]);
        $hydrated = hydrateUsers($pdo, [$stmt->fetch()])[0];

        sendJson([
            'user'  => $hydrated,
            'token' => base64_encode($hydrated['uid'] . ':' . time()),
        ], 201);
        break;

    case 'reset_password':
        $email = strtolower(trim((string)($body['email'] ?? '')));
        $newPassword = (string)($body['new_password'] ?? '');
        if ($email === '' || strlen($newPassword) < 6) {
            sendError('Valid email and new password (min 6 chars) are required', 422);
        }

        $stmt = $pdo->prepare('SELECT id, name FROM users WHERE LOWER(email) = ? LIMIT 1');
        $stmt->execute([$email]);
        $user = $stmt->fetch();
        if (!$user) {
            sendError('No account found with this email', 404);
        }

        $hash = password_hash($newPassword, PASSWORD_BCRYPT);
        $pdo->prepare('UPDATE users SET password_hash = ? WHERE id = ?')->execute([$hash, (int)$user['id']]);
        logActivity($pdo, (int)$user['id'], 'user', 'Password reset', "{$user['name']} reset their password");
        sendJson(['message' => 'Password updated successfully']);
        break;

    case 'change_password':
        $userId = (int)($body['user_id'] ?? 0);
        $currentPassword = (string)($body['current_password'] ?? '');
        $newPassword = (string)($body['new_password'] ?? '');
        $skipVerify = !empty($body['admin_override']);

        if ($userId <= 0 || strlen($newPassword) < 6) {
            sendError('Valid user_id and new_password (min 6 chars) are required', 422);
        }

        $stmt = $pdo->prepare('SELECT id, name, password_hash FROM users WHERE id = ? LIMIT 1');
        $stmt->execute([$userId]);
        $user = $stmt->fetch();
        if (!$user) {
            sendError('User not found', 404);
        }

        if (!$skipVerify && !password_verify($currentPassword, (string)$user['password_hash'])) {
            sendError('Current password is incorrect', 401);
        }

        $hash = password_hash($newPassword, PASSWORD_BCRYPT);
        $pdo->prepare('UPDATE users SET password_hash = ? WHERE id = ?')->execute([$hash, $userId]);
        logActivity($pdo, $userId, 'user', 'Password updated', "Security credentials updated for {$user['name']}");
        sendJson(['message' => 'Password changed successfully']);
        break;

    default:
        sendError('Unknown auth action', 404);
}
