<?php
declare(strict_types=1);

require_once __DIR__ . '/config/database.php';
handleCors();

$pdo = getDb();
$method = $_SERVER['REQUEST_METHOD'];

switch ($method) {
    case 'GET':
        $id = isset($_GET['id']) ? (int)$_GET['id'] : 0;
        if ($id > 0) {
            $stmt = $pdo->prepare('SELECT * FROM users WHERE id = ? LIMIT 1');
            $stmt->execute([$id]);
            $row = $stmt->fetch();
            if (!$row) {
                sendError('User not found', 404);
            }
            sendJson(hydrateUsers($pdo, [$row])[0]);
        }

        $where = ['1=1'];
        $params = [];

        if (!empty($_GET['mentors_only'])) {
            $where[] = "role IN ('Mentor', 'Senior Mentor') AND status = 'Active'";
        }
        if (!empty($_GET['exclude_user_id'])) {
            $where[] = 'id != ?';
            $params[] = (int)$_GET['exclude_user_id'];
        }
        if (!empty($_GET['status']) && $_GET['status'] !== 'All') {
            $where[] = 'status = ?';
            $params[] = (string)$_GET['status'];
        }
        if (!empty($_GET['role']) && $_GET['role'] !== 'All') {
            $where[] = 'role = ?';
            $params[] = (string)$_GET['role'];
        }
        if (!empty($_GET['q'])) {
            $q = '%' . trim((string)$_GET['q']) . '%';
            $where[] = '(name LIKE ? OR email LIKE ? OR title LIKE ? OR location LIKE ? OR id IN (SELECT user_id FROM user_skills WHERE skill_name LIKE ?))';
            array_push($params, $q, $q, $q, $q, $q);
        }
        if (!empty($_GET['category']) && $_GET['category'] !== 'All') {
            $cat = trim((string)$_GET['category']);
            $where[] = 'id IN (
                SELECT us.user_id FROM user_skills us
                LEFT JOIN skills s ON s.id = us.skill_id
                LEFT JOIN categories c ON c.id = s.category_id
                WHERE us.relation_type = "offer" AND (c.name LIKE ? OR s.tag_label LIKE ? OR us.skill_name LIKE ?)
            )';
            $catLike = '%' . $cat . '%';
            array_push($params, $catLike, $catLike, $catLike);
        }

        $sql = 'SELECT * FROM users WHERE ' . implode(' AND ', $where) . ' ORDER BY swaps_count DESC, id ASC';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $users = hydrateUsers($pdo, $stmt->fetchAll());
        sendJson($users);
        break;

    case 'POST':
        $body = readJsonBody();
        $name = trim((string)($body['name'] ?? ''));
        $email = strtolower(trim((string)($body['email'] ?? '')));
        $password = (string)($body['password'] ?? '123456');
        $role = (string)($body['role'] ?? 'Learner');
        $title = trim((string)($body['title'] ?? 'SkillSwap Member'));
        $location = trim((string)($body['location'] ?? ''));
        $bio = trim((string)($body['bio'] ?? ''));
        $status = (string)($body['status'] ?? 'Active');
        $avatarColor = trim((string)($body['avatar_color'] ?? '#38BDF8'));

        if ($name === '' || $email === '') {
            sendError('Name and email are required', 422);
        }
        if (!in_array($role, ['Learner', 'Mentor', 'Senior Mentor', 'Admin'], true)) {
            $role = 'Learner';
        }
        if (!in_array($status, ['Active', 'Pending', 'Suspended'], true)) {
            $status = 'Active';
        }

        $dup = $pdo->prepare('SELECT id FROM users WHERE LOWER(email) = ? LIMIT 1');
        $dup->execute([$email]);
        if ($dup->fetch()) {
            sendError('Email already exists', 409);
        }

        $uid = generateUid('usr');
        $hash = password_hash($password, PASSWORD_BCRYPT);
        $ins = $pdo->prepare(
            'INSERT INTO users (uid, name, email, password_hash, role, title, bio, location, avatar_color, status, is_verified)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1)'
        );
        $ins->execute([$uid, $name, $email, $hash, $role, $title, $bio, $location, $avatarColor, $status]);
        $newId = (int)$pdo->lastInsertId();

        if (!empty($body['skills_offer']) && is_array($body['skills_offer'])) {
            replaceUserSkills($pdo, $newId, 'offer', $body['skills_offer']);
        }
        if (!empty($body['skills_learn']) && is_array($body['skills_learn'])) {
            replaceUserSkills($pdo, $newId, 'learn', $body['skills_learn']);
        }

        logActivity($pdo, $newId, 'user', 'User created by Admin', "$name ($role) added to platform", "Email: $email");

        $stmt = $pdo->prepare('SELECT * FROM users WHERE id = ?');
        $stmt->execute([$newId]);
        sendJson(hydrateUsers($pdo, [$stmt->fetch()])[0], 201);
        break;

    case 'PUT':
    case 'PATCH':
        $body = readJsonBody();
        $id = (int)($body['id'] ?? $_GET['id'] ?? 0);
        if ($id <= 0) {
            sendError('User id is required', 422);
        }

        $stmt = $pdo->prepare('SELECT * FROM users WHERE id = ? LIMIT 1');
        $stmt->execute([$id]);
        $existing = $stmt->fetch();
        if (!$existing) {
            sendError('User not found', 404);
        }

        $fields = [];
        $params = [];
        $updatable = [
            'name'             => 'string',
            'email'            => 'email',
            'role'             => 'string',
            'title'            => 'string',
            'bio'              => 'string',
            'location'         => 'string',
            'avatar_color'     => 'string',
            'avatar_url'       => 'string',
            'goal'             => 'string',
            'experience_level' => 'string',
            'status'           => 'string',
            'is_verified'      => 'bool',
            'is_online'        => 'bool',
        ];

        foreach ($updatable as $col => $type) {
            if (array_key_exists($col, $body)) {
                $val = $body[$col];
                if ($type === 'email') {
                    $val = strtolower(trim((string)$val));
                } elseif ($type === 'bool') {
                    $val = $val ? 1 : 0;
                } else {
                    $val = trim((string)$val);
                }
                $fields[] = "$col = ?";
                $params[] = $val;
            }
        }

        if (!empty($fields)) {
            $params[] = $id;
            $sql = 'UPDATE users SET ' . implode(', ', $fields) . ' WHERE id = ?';
            $pdo->prepare($sql)->execute($params);
        }

        if (array_key_exists('skills_offer', $body) && is_array($body['skills_offer'])) {
            replaceUserSkills($pdo, $id, 'offer', $body['skills_offer']);
        }
        if (array_key_exists('skills_learn', $body) && is_array($body['skills_learn'])) {
            replaceUserSkills($pdo, $id, 'learn', $body['skills_learn']);
        }

        if (isset($body['status']) && $body['status'] !== $existing['status']) {
            logActivity(
                $pdo,
                $id,
                'user',
                "User status updated to {$body['status']}",
                "{$existing['name']} account status changed from {$existing['status']} to {$body['status']}"
            );
        }

        $stmt = $pdo->prepare('SELECT * FROM users WHERE id = ?');
        $stmt->execute([$id]);
        sendJson(hydrateUsers($pdo, [$stmt->fetch()])[0]);
        break;

    case 'DELETE':
        $id = (int)($_GET['id'] ?? readJsonBody()['id'] ?? 0);
        if ($id <= 0) {
            sendError('User id is required', 422);
        }

        $stmt = $pdo->prepare('SELECT id, name, role FROM users WHERE id = ? LIMIT 1');
        $stmt->execute([$id]);
        $user = $stmt->fetch();
        if (!$user) {
            sendError('User not found', 404);
        }
        if ($user['role'] === 'Admin') {
            sendError('Cannot delete primary Admin account', 403);
        }

        $pdo->prepare('DELETE FROM users WHERE id = ?')->execute([$id]);
        logActivity($pdo, null, 'user', 'User deleted', "{$user['name']} was removed from platform");
        sendJson(['deleted' => true, 'id' => $id]);
        break;

    default:
        sendError('Method not allowed', 405);
}
