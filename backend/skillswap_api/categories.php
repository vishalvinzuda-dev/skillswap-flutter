<?php
declare(strict_types=1);

require_once __DIR__ . '/config/database.php';
handleCors();

$pdo = getDb();
$method = $_SERVER['REQUEST_METHOD'];

switch ($method) {
    case 'GET':
        $where = ['1=1'];
        $params = [];

        if (!empty($_GET['active_only'])) {
            $where[] = 'c.is_active = 1';
        }
        if (!empty($_GET['q'])) {
            $q = '%' . trim((string)$_GET['q']) . '%';
            $where[] = '(c.name LIKE ? OR c.description LIKE ?)';
            array_push($params, $q, $q);
        }

        $sql = 'SELECT c.*,
                    COUNT(CASE WHEN s.approval_status = "Approved" THEN 1 END) AS skills_count,
                    COUNT(s.id) AS total_skills_count
                FROM categories c
                LEFT JOIN skills s ON s.category_id = c.id
                WHERE ' . implode(' AND ', $where) . '
                GROUP BY c.id
                ORDER BY c.sort_order ASC, c.id ASC';

        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $rows = array_map(static function (array $row): array {
            $row['id'] = (int)$row['id'];
            $row['is_active'] = (bool)$row['is_active'];
            $row['sort_order'] = (int)$row['sort_order'];
            $row['skills_count'] = (int)$row['skills_count'];
            $row['total_skills_count'] = (int)$row['total_skills_count'];
            return $row;
        }, $stmt->fetchAll());

        sendJson($rows);
        break;

    case 'POST':
        $body = readJsonBody();
        $name = trim((string)($body['name'] ?? ''));
        $description = trim((string)($body['description'] ?? ''));
        $iconKey = trim((string)($body['icon_key'] ?? 'category'));
        $colorHex = trim((string)($body['color_hex'] ?? '#7555F6'));
        $isActive = array_key_exists('is_active', $body) ? ($body['is_active'] ? 1 : 0) : 1;
        $sortOrder = (int)($body['sort_order'] ?? 0);

        if ($name === '') {
            sendError('Category name is required', 422);
        }

        $uid = generateUid('cat');
        $slug = slugify($name);
        $ins = $pdo->prepare(
            'INSERT INTO categories (uid, name, slug, description, icon_key, color_hex, is_active, sort_order)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?)'
        );
        $ins->execute([$uid, $name, $slug, $description, $iconKey, $colorHex, $isActive, $sortOrder]);
        $newId = (int)$pdo->lastInsertId();

        logActivity($pdo, null, 'system', 'Category created', "Added category '$name'");

        $stmt = $pdo->prepare('SELECT *, 0 AS skills_count, 0 AS total_skills_count FROM categories WHERE id = ?');
        $stmt->execute([$newId]);
        $row = $stmt->fetch();
        $row['id'] = (int)$row['id'];
        $row['is_active'] = (bool)$row['is_active'];
        $row['skills_count'] = 0;
        sendJson($row, 201);
        break;

    case 'PUT':
    case 'PATCH':
        $body = readJsonBody();
        $id = (int)($body['id'] ?? $_GET['id'] ?? 0);
        if ($id <= 0) {
            sendError('Category id is required', 422);
        }

        $stmt = $pdo->prepare('SELECT * FROM categories WHERE id = ? LIMIT 1');
        $stmt->execute([$id]);
        $existing = $stmt->fetch();
        if (!$existing) {
            sendError('Category not found', 404);
        }

        $fields = [];
        $params = [];
        foreach (['name', 'description', 'icon_key', 'color_hex'] as $col) {
            if (array_key_exists($col, $body)) {
                $fields[] = "$col = ?";
                $params[] = trim((string)$body[$col]);
            }
        }
        if (array_key_exists('name', $body)) {
            $fields[] = 'slug = ?';
            $params[] = slugify((string)$body['name']);
        }
        if (array_key_exists('is_active', $body)) {
            $fields[] = 'is_active = ?';
            $params[] = $body['is_active'] ? 1 : 0;
        }
        if (array_key_exists('sort_order', $body)) {
            $fields[] = 'sort_order = ?';
            $params[] = (int)$body['sort_order'];
        }

        if (!empty($fields)) {
            $params[] = $id;
            $pdo->prepare('UPDATE categories SET ' . implode(', ', $fields) . ' WHERE id = ?')->execute($params);
            logActivity($pdo, null, 'system', 'Category updated', "Updated category '{$existing['name']}'");
        }

        $stmt = $pdo->prepare(
            'SELECT c.*, COUNT(CASE WHEN s.approval_status = "Approved" THEN 1 END) AS skills_count
             FROM categories c LEFT JOIN skills s ON s.category_id = c.id WHERE c.id = ? GROUP BY c.id'
        );
        $stmt->execute([$id]);
        $row = $stmt->fetch();
        $row['id'] = (int)$row['id'];
        $row['is_active'] = (bool)$row['is_active'];
        $row['skills_count'] = (int)$row['skills_count'];
        sendJson($row);
        break;

    case 'DELETE':
        $id = (int)($_GET['id'] ?? readJsonBody()['id'] ?? 0);
        if ($id <= 0) {
            sendError('Category id is required', 422);
        }
        $stmt = $pdo->prepare('SELECT name FROM categories WHERE id = ? LIMIT 1');
        $stmt->execute([$id]);
        $cat = $stmt->fetch();
        if (!$cat) {
            sendError('Category not found', 404);
        }

        $pdo->prepare('DELETE FROM categories WHERE id = ?')->execute([$id]);
        logActivity($pdo, null, 'system', 'Category deleted', "Removed category '{$cat['name']}'");
        sendJson(['deleted' => true, 'id' => $id]);
        break;

    default:
        sendError('Method not allowed', 405);
}
