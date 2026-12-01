import 'dart:math';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/admin_models.dart';
import '../models/app_user.dart';
import '../models/category_model.dart';
import '../models/swap_session_models.dart';
import '../services/recent_search_cookie.dart';
import 'repositories.dart';
import 'rtdb_seeder.dart';

const String _rtdbUrl =
    'https://skill-swap-efe06-default-rtdb.asia-southeast1.firebasedatabase.app';

FirebaseDatabase get _rtdb =>
    FirebaseDatabase.instanceFor(app: Firebase.app(), databaseURL: _rtdbUrl);

DatabaseReference _ref(String path) => _rtdb.ref(path);

Map<String, dynamic> _toMap(Object? raw) {
  if (raw is! Map) return <String, dynamic>{};
  final result = <String, dynamic>{};
  raw.forEach((key, value) {
    final k = key.toString();
    if (value is Map) {
      result[k] = _toMap(value);
    } else if (value is List) {
      result[k] = value.map((e) => e is Map ? _toMap(e) : e).toList();
    } else {
      result[k] = value;
    }
  });
  return result;
}

List<Map<String, dynamic>> _extractMaps(Object? raw) {
  if (raw == null) return [];
  final list = <Map<String, dynamic>>[];
  if (raw is List) {
    for (final item in raw) {
      if (item is Map) list.add(_toMap(item));
    }
  } else if (raw is Map) {
    for (final value in raw.values) {
      if (value is Map) list.add(_toMap(value));
    }
  }
  return list;
}

Future<List<Map<String, dynamic>>> _getNodeMaps(String node) async {
  await RtdbSeeder.ensureSeeded();
  final snap = await _ref(node).get();
  return _extractMaps(snap.value);
}

Future<Map<String, dynamic>?> _getDocMap(String node, Object id) async {
  await RtdbSeeder.ensureSeeded();
  final snap = await _ref('$node/$id').get();
  if (!snap.exists || snap.value == null) return null;
  return _toMap(snap.value);
}

Future<int> _nextId(String node) async {
  final snap = await _ref(node).get();
  final items = _extractMaps(snap.value);
  var maxId = 0;
  for (final item in items) {
    final id = (item['id'] as num?)?.toInt() ?? 0;
    if (id > maxId) maxId = id;
  }
  return maxId + 1;
}

Future<void> _logActivity({
  int? actorUserId,
  required String type,
  required String title,
  String subtitle = '',
  String details = '',
}) async {
  final id = await _nextId('activity_logs');
  await _ref('activity_logs/$id').set({
    'id': id,
    'actor_user_id': actorUserId,
    'activity_type': type,
    'title': title,
    'subtitle': subtitle,
    'details': details,
    'created_at': DateTime.now().toIso8601String(),
  });
}

class RtdbAuthRepository implements AuthRepository {
  @override
  Future<AppUser> login({
    required String email,
    required String password,
    bool requireAdmin = false,
  }) async {
    final normalized = email.trim().toLowerCase();
    final users = await _getNodeMaps('users');
    Map<String, dynamic>? matched;
    for (final u in users) {
      if ((u['email'] ?? '').toString().trim().toLowerCase() == normalized) {
        matched = u;
        break;
      }
    }
    if (matched == null) {
      throw Exception('No account found for $email');
    }
    final storedPass = (matched['password'] ?? '').toString();
    if (storedPass != password) {
      throw Exception('Invalid email or password');
    }
    final status = (matched['status'] ?? 'Active').toString();
    if (status == 'Suspended') {
      throw Exception('Your account is currently suspended. Please contact support.');
    }
    final user = AppUser.fromMap(matched);
    if (requireAdmin && !user.isAdmin) {
      throw Exception('Admin access required');
    }
    await _ref('users/${user.id}').update({'is_online': true});
    return AppUser.fromMap({...matched, 'is_online': true});
  }

  @override
  Future<void> logout(int userId) async {
    if (userId <= 0 || Firebase.apps.isEmpty) return;
    await _ref('users/$userId').update({'is_online': false});
  }

  @override
  Future<AppUser> signup({
    required String name,
    required String email,
    required String password,
    String location = '',
    String goal = 'both',
    String experienceLevel = 'Intermediate',
    List<String> interests = const [],
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final users = await _getNodeMaps('users');
    for (final u in users) {
      if ((u['email'] ?? '').toString().trim().toLowerCase() == normalizedEmail) {
        throw Exception('An account with this email already exists.');
      }
    }
    final id = await _nextId('users');
    final now = DateTime.now().toIso8601String();
    final role = goal == 'learn' ? 'Learner' : 'Mentor';
    final skillsOffer = goal == 'learn' ? <String>[] : List<String>.from(interests);
    final skillsLearn = goal == 'teach' ? <String>[] : List<String>.from(interests);
    final docData = {
      'id': id,
      'uid': 'usr_$id',
      'name': name.trim(),
      'email': normalizedEmail,
      'password': password,
      'role': role,
      'title': '$experienceLevel $role',
      'bio': '',
      'location': location.trim(),
      'avatar_color': '#7555F6',
      'avatar_url': '',
      'goal': goal,
      'experience_level': experienceLevel,
      'status': 'Active',
      'is_verified': true,
      'is_online': true,
      'rating': 5.0,
      'swaps_count': 0,
      'skills_count': skillsOffer.length + skillsLearn.length,
      'skills_offer': skillsOffer,
      'skills_learn': skillsLearn,
      'bookmarked_skills': <String>[],
      'blocked_users': <int>[],
      'created_at': now,
    };
    await _ref('users/$id').set(docData);
    await _logActivity(
      actorUserId: id,
      type: 'user',
      title: 'New user registered',
      subtitle: '${name.trim()} joined the platform',
      details: location.isNotEmpty ? 'From $location' : '',
    );
    return AppUser.fromMap(docData);
  }

  @override
  Future<String> requestPasswordReset({required String email}) async {
    final normalized = email.trim().toLowerCase();
    final users = await _getNodeMaps('users');
    Map<String, dynamic>? matched;
    for (final u in users) {
      if ((u['email'] ?? '').toString().trim().toLowerCase() == normalized) {
        matched = u;
        break;
      }
    }
    if (matched == null) {
      throw Exception('No account found for $email');
    }
    final code = (100000 + Random().nextInt(900000)).toString();
    final userId = matched['id'];
    await _ref('password_resets/$userId').set({
      'user_id': userId,
      'email': normalized,
      'code': code,
      'created_at': DateTime.now().toIso8601String(),
    });
    return code;
  }

  @override
  Future<bool> verifyPasswordResetCode({
    required String email,
    required String code,
  }) async {
    final normalized = email.trim().toLowerCase();
    final users = await _getNodeMaps('users');
    for (final u in users) {
      if ((u['email'] ?? '').toString().trim().toLowerCase() == normalized) {
        final snap = await _ref('password_resets/${u['id']}').get();
        if (!snap.exists || snap.value == null) return false;
        final data = _toMap(snap.value);
        return (data['code'] ?? '').toString().trim() == code.trim();
      }
    }
    return false;
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String newPassword,
  }) async {
    final normalized = email.trim().toLowerCase();
    final users = await _getNodeMaps('users');
    for (final u in users) {
      if ((u['email'] ?? '').toString().trim().toLowerCase() == normalized) {
        final id = u['id'];
        await _ref('users/$id').update({'password': newPassword});
        await _ref('password_resets/$id').remove();
        await _logActivity(
          actorUserId: (id as num?)?.toInt(),
          type: 'user',
          title: 'Password reset',
          subtitle: '${u['name'] ?? email} reset their password',
        );
        return;
      }
    }
    throw Exception('No account found for $email');
  }

  @override
  Future<void> changePassword({
    required int userId,
    required String currentPassword,
    required String newPassword,
    bool adminOverride = false,
  }) async {
    final data = await _getDocMap('users', userId);
    if (data == null) throw Exception('User not found');
    if (!adminOverride && (data['password'] ?? '').toString() != currentPassword) {
      throw Exception('Current password is incorrect');
    }
    await _ref('users/$userId').update({'password': newPassword});
    await _logActivity(
      actorUserId: userId,
      type: 'user',
      title: 'Password updated',
      subtitle: 'Security credentials updated for ${data['name'] ?? 'User'}',
    );
  }
}

class RtdbUserRepository implements UserRepository {
  @override
  Future<AppUser> getUserById(int id) async {
    final data = await _getDocMap('users', id);
    if (data == null) throw Exception('User not found');
    return AppUser.fromMap(data);
  }

  @override
  Future<List<AppUser>> getUsers({
    bool mentorsOnly = false,
    int? excludeUserId,
    String? status,
    String? role,
    String? query,
    String? category,
  }) async {
    final raw = await _getNodeMaps('users');
    var list = raw.map(AppUser.fromMap).toList();
    if (excludeUserId != null) {
      AppUser? currentUser;
      for (final u in list) {
        if (u.id == excludeUserId) {
          currentUser = u;
          break;
        }
      }
      final blockedIds = currentUser?.blockedUserIds.toSet() ?? const <int>{};
      list = list
          .where((u) => u.id != excludeUserId && !blockedIds.contains(u.id))
          .toList();
    }
    if (mentorsOnly) {
      list = list
          .where((u) =>
              !u.isAdmin &&
              (u.role.toLowerCase().contains('mentor') || u.skillsOffer.isNotEmpty))
          .toList();
    }
    if (status != null && status.isNotEmpty && status != 'All') {
      list = list.where((u) => u.status == status).toList();
    }
    if (role != null && role.isNotEmpty && role != 'All') {
      list = list.where((u) => u.role == role).toList();
    }
    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      list = list
          .where((u) =>
              u.name.toLowerCase().contains(q) ||
              u.email.toLowerCase().contains(q) ||
              u.title.toLowerCase().contains(q) ||
              u.skillsOffer.any((s) => s.toLowerCase().contains(q)))
          .toList();
    }
    if (category != null && category.trim().isNotEmpty) {
      final c = category.trim().toLowerCase();
      list = list
          .where((u) =>
              u.skillsOffer.any((s) => s.toLowerCase().contains(c)) ||
              u.title.toLowerCase().contains(c) ||
              u.bio.toLowerCase().contains(c))
          .toList();
    }
    list.sort((a, b) => b.id.compareTo(a.id));
    return list;
  }

  @override
  Future<AppUser> createUser({
    required String name,
    required String email,
    required String password,
    String role = 'Learner',
    String title = 'SkillSwap Member',
    String location = '',
    String bio = '',
    String status = 'Active',
    List<String> skillsOffer = const [],
    List<String> skillsLearn = const [],
  }) async {
    final id = await _nextId('users');
    final docData = {
      'id': id,
      'uid': 'usr_$id',
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'password': password,
      'role': role,
      'title': title,
      'bio': bio,
      'location': location,
      'avatar_color': '#7555F6',
      'avatar_url': '',
      'goal': 'both',
      'experience_level': 'Intermediate',
      'status': status,
      'is_verified': role.toLowerCase().contains('mentor'),
      'is_online': true,
      'rating': 5.0,
      'swaps_count': 0,
      'skills_count': skillsOffer.length + skillsLearn.length,
      'skills_offer': skillsOffer,
      'skills_learn': skillsLearn,
      'bookmarked_skills': <String>[],
      'blocked_users': <int>[],
      'created_at': DateTime.now().toIso8601String(),
    };
    await _ref('users/$id').set(docData);
    await _logActivity(
      actorUserId: id,
      type: 'user',
      title: 'User created',
      subtitle: '${name.trim()} ($role)',
    );
    return AppUser.fromMap(docData);
  }

  @override
  Future<AppUser> updateUser({
    required int id,
    String? name,
    String? role,
    String? title,
    String? bio,
    String? location,
    String? avatarColorHex,
    String? avatarUrl,
    String? status,
    bool? isVerified,
    List<String>? skillsOffer,
    List<String>? skillsLearn,
  }) async {
    final updates = <String, dynamic>{};
    if (name != null) updates['name'] = name;
    if (role != null) updates['role'] = role;
    if (title != null) updates['title'] = title;
    if (bio != null) updates['bio'] = bio;
    if (location != null) updates['location'] = location;
    if (avatarColorHex != null) updates['avatar_color'] = avatarColorHex;
    if (avatarUrl != null) updates['avatar_url'] = avatarUrl;
    if (status != null) updates['status'] = status;
    if (isVerified != null) updates['is_verified'] = isVerified;
    if (skillsOffer != null) updates['skills_offer'] = skillsOffer;
    if (skillsLearn != null) updates['skills_learn'] = skillsLearn;

    if (skillsOffer != null || skillsLearn != null) {
      final existing = await _getDocMap('users', id);
      final offerCount =
          skillsOffer?.length ?? ((existing?['skills_offer'] as List?)?.length ?? 0);
      final learnCount =
          skillsLearn?.length ?? ((existing?['skills_learn'] as List?)?.length ?? 0);
      updates['skills_count'] = offerCount + learnCount;
    }

    await _ref('users/$id').update(updates);
    final updated = await _getDocMap('users', id);
    return AppUser.fromMap(updated ?? updates);
  }

  @override
  Future<void> deleteUser(int id) async {
    final existing = await _getDocMap('users', id);
    await _ref('users/$id').remove();
    if (existing != null) {
      await _logActivity(
        actorUserId: null,
        type: 'user',
        title: 'User deleted',
        subtitle: '${existing['name'] ?? 'User #$id'} removed by admin',
      );
    }
  }

  @override
  Future<void> reportUser({
    required int reporterId,
    required int reportedUserId,
    String reason = '',
  }) async {
    final id = await _nextId('reports');
    final reportedDoc = await _getDocMap('users', reportedUserId);
    final reporterDoc = reporterId > 0 ? await _getDocMap('users', reporterId) : null;
    await _ref('reports/$id').set({
      'id': id,
      'reporter_id': reporterId,
      'reported_user_id': reportedUserId,
      'reason': reason.isEmpty ? 'Profile flagged by user' : reason,
      'status': 'Open',
      'created_at': DateTime.now().toIso8601String(),
    });
    await _logActivity(
      actorUserId: reporterId > 0 ? reporterId : null,
      type: 'user',
      title: 'Profile reported',
      subtitle:
          '${reportedDoc?['name'] ?? 'User #$reportedUserId'} reported by ${reporterDoc?['name'] ?? 'User'}',
      details: reason,
    );
  }

  @override
  Future<void> blockUser({
    required int userId,
    required int targetUserId,
  }) async {
    if (userId <= 0 || targetUserId <= 0) return;
    final doc = await _getDocMap('users', userId);
    final current = ((doc?['blocked_users'] as List?) ?? const [])
        .map((e) => (e as num?)?.toInt())
        .whereType<int>()
        .toList();
    if (!current.contains(targetUserId)) {
      current.add(targetUserId);
      await _ref('users/$userId').update({'blocked_users': current});
    }
  }
}

class RtdbCategoryRepository implements CategoryRepository {
  @override
  Future<List<CategoryModel>> getCategories({
    bool activeOnly = false,
    String? query,
  }) async {
    final results = await Future.wait([
      _getNodeMaps('categories'),
      _getNodeMaps('skills'),
    ]);
    final raw = results[0];
    final skills = results[1];

    final counts = <int, int>{};
    for (final s in skills) {
      final status = (s['approval_status'] ?? 'Approved').toString();
      if (activeOnly && status != 'Approved') continue;
      final catId = (s['category_id'] as num?)?.toInt() ?? 0;
      if (catId > 0) {
        counts[catId] = (counts[catId] ?? 0) + 1;
      }
    }

    var list = raw.map((c) {
      final id = (c['id'] as num?)?.toInt() ?? 0;
      return CategoryModel.fromMap({
        ...c,
        'skills_count': counts[id] ?? (c['skills_count'] as num?)?.toInt() ?? 0,
      });
    }).toList();

    if (activeOnly) {
      list = list.where((c) => c.isActive).toList();
    }
    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      list = list
          .where((c) =>
              c.name.toLowerCase().contains(q) ||
              c.description.toLowerCase().contains(q))
          .toList();
    }
    list.sort((a, b) => a.id.compareTo(b.id));
    return list;
  }

  @override
  Future<CategoryModel> createCategory({
    required String name,
    String description = '',
    String iconKey = 'category',
    String colorHex = '#7555F6',
    bool isActive = true,
  }) async {
    final id = await _nextId('categories');
    final cleanName = name.trim();
    final slug = cleanName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    final data = {
      'id': id,
      'uid': 'cat_$id',
      'name': cleanName,
      'slug': slug,
      'description': description.trim(),
      'icon_key': iconKey,
      'color_hex': colorHex,
      'is_active': isActive,
      'sort_order': id,
    };
    await _ref('categories/$id').set(data);
    await _logActivity(
      type: 'system',
      title: 'Category "$cleanName" created',
      subtitle: 'Added to SkillSwap catalog',
    );
    return CategoryModel.fromMap(data);
  }

  @override
  Future<CategoryModel> updateCategory({
    required int id,
    String? name,
    String? description,
    String? iconKey,
    String? colorHex,
    bool? isActive,
  }) async {
    final updates = <String, dynamic>{};
    if (name != null) updates['name'] = name;
    if (description != null) updates['description'] = description;
    if (iconKey != null) updates['icon_key'] = iconKey;
    if (colorHex != null) updates['color_hex'] = colorHex;
    if (isActive != null) updates['is_active'] = isActive;
    await _ref('categories/$id').update(updates);
    return CategoryModel.fromMap((await _getDocMap('categories', id))!);
  }

  @override
  Future<void> deleteCategory(int id) async {
    final existing = await _getDocMap('categories', id);
    await _ref('categories/$id').remove();
    if (existing != null) {
      await _logActivity(
        type: 'system',
        title: 'Category "${existing['name'] ?? id}" deleted',
        subtitle: 'Removed by administrator',
      );
    }
  }
}

class RtdbSkillRepository implements SkillRepository {
  @override
  Future<List<SkillModel>> getSkills({
    int? userId,
    int? categoryId,
    String? categoryName,
    String? approvalStatus,
    bool featuredOnly = false,
    String? query,
  }) async {
    final raw = await _getNodeMaps('skills');
    Set<String> bookmarkedSet = {};
    if (userId != null && userId > 0) {
      final userDoc = await _getDocMap('users', userId);
      final bm = List<String>.from((userDoc?['bookmarked_skills'] as List?) ?? const []);
      bookmarkedSet = bm.map((e) => e.trim().toLowerCase()).toSet();
    }

    var list = raw.map((m) {
      final skill = SkillModel.fromMap(m);
      final isBm = bookmarkedSet.contains(skill.title.trim().toLowerCase());
      return isBm ? skill.copyWith(isBookmarked: true) : skill;
    }).toList();

    if (categoryId != null) {
      list = list.where((s) => s.categoryId == categoryId).toList();
    }
    if (categoryName != null && categoryName.trim().isNotEmpty) {
      final normalizedCat = categoryName
          .trim()
          .replaceAll(RegExp(r'\s+Skills$', caseSensitive: false), '')
          .toLowerCase();
      list = list
          .where((s) =>
              s.categoryName.toLowerCase().contains(normalizedCat) ||
              s.tagLabel.toLowerCase().contains(normalizedCat))
          .toList();
    }
    if (approvalStatus != null && approvalStatus.isNotEmpty) {
      list = list
          .where((s) =>
              s.approvalStatus.toLowerCase() == approvalStatus.toLowerCase())
          .toList();
    }
    if (featuredOnly) {
      list = list.where((s) => s.isFeatured).toList();
    }
    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      list = list
          .where((s) =>
              s.title.toLowerCase().contains(q) ||
              s.description.toLowerCase().contains(q) ||
              s.categoryName.toLowerCase().contains(q) ||
              s.tagLabel.toLowerCase().contains(q))
          .toList();
    }
    list.sort((a, b) {
      if (a.isFeatured != b.isFeatured) {
        return a.isFeatured ? -1 : 1;
      }
      return b.id.compareTo(a.id);
    });
    return list;
  }

  @override
  Future<SkillModel> createSkill({
    required int categoryId,
    required String title,
    String description = '',
    String level = 'Intermediate',
    String sessionsFormat = '3 Sessions • 1 hr each',
    String iconKey = 'star',
    String tagLabel = 'GENERAL',
    int? requestedByUserId,
    String approvalStatus = 'Pending',
    bool isFeatured = false,
  }) async {
    final id = await _nextId('skills');
    final catDoc = await _getDocMap('categories', categoryId);
    final catName = (catDoc?['name'] ?? 'General').toString();
    String? requesterName;
    if (requestedByUserId != null) {
      final uDoc = await _getDocMap('users', requestedByUserId);
      requesterName = uDoc?['name']?.toString();
    }
    final data = {
      'id': id,
      'uid': 'sk_$id',
      'category_id': categoryId,
      'category_name': catName,
      'title': title.trim(),
      'description': description.trim(),
      'level': level,
      'sessions_format': sessionsFormat,
      'icon_key': iconKey,
      'tag_label': tagLabel,
      'tag_bg_hex': '#EEF2FF',
      'tag_text_hex': '#4F46E5',
      'requested_by_user_id': requestedByUserId,
      'requester_name': requesterName ?? 'Admin',
      'requested_by_name': requesterName ?? 'Admin',
      'approval_status': approvalStatus,
      'is_featured': isFeatured,
      'created_at': DateTime.now().toIso8601String(),
    };
    await _ref('skills/$id').set(data);
    await _logActivity(
      actorUserId: requestedByUserId,
      type: 'skill',
      title: 'Skill "$title" created',
      subtitle: '$catName • $approvalStatus',
      details: description.trim(),
    );
    return SkillModel.fromMap(data);
  }

  @override
  Future<SkillModel> updateSkill({
    required int id,
    int? categoryId,
    String? title,
    String? description,
    String? level,
    String? sessionsFormat,
    String? approvalStatus,
    bool? isFeatured,
  }) async {
    final existing = await _getDocMap('skills', id);
    final updates = <String, dynamic>{};
    if (categoryId != null) {
      updates['category_id'] = categoryId;
      final catDoc = await _getDocMap('categories', categoryId);
      if (catDoc != null) updates['category_name'] = catDoc['name'];
    }
    if (title != null) updates['title'] = title;
    if (description != null) updates['description'] = description;
    if (level != null) updates['level'] = level;
    if (sessionsFormat != null) updates['sessions_format'] = sessionsFormat;
    if (approvalStatus != null) updates['approval_status'] = approvalStatus;
    if (isFeatured != null) updates['is_featured'] = isFeatured;
    await _ref('skills/$id').update(updates);

    if (approvalStatus != null &&
        existing != null &&
        existing['approval_status'] != approvalStatus) {
      await _logActivity(
        actorUserId: (existing['requested_by_user_id'] as num?)?.toInt(),
        type: 'skill',
        title: "Skill '${existing['title']}' $approvalStatus",
        subtitle:
            "Moderation status changed from ${existing['approval_status']} to $approvalStatus",
      );
    }

    return SkillModel.fromMap((await _getDocMap('skills', id))!);
  }

  @override
  Future<void> deleteSkill(int id) async {
    final existing = await _getDocMap('skills', id);
    await _ref('skills/$id').remove();
    if (existing != null) {
      await _logActivity(
        type: 'skill',
        title: "Skill '${existing['title']}' deleted",
        subtitle: 'Removed by administrator',
      );
    }
  }

  @override
  Future<bool> toggleBookmark({
    required int userId,
    required String skillName,
    int? skillId,
  }) async {
    final doc = await _getDocMap('users', userId);
    final current = List<String>.from(doc?['bookmarked_skills'] ?? []);
    final added = !current.contains(skillName);
    if (added) {
      current.add(skillName);
    } else {
      current.remove(skillName);
    }
    await _ref('users/$userId').update({'bookmarked_skills': current});
    return added;
  }

  @override
  Future<void> addUserSkill({
    required int userId,
    required String skillName,
    required String relationType,
  }) async {
    final doc = await _getDocMap('users', userId);
    final field = relationType == 'offer' ? 'skills_offer' : 'skills_learn';
    final current = List<String>.from(doc?[field] ?? []);
    if (!current.contains(skillName)) {
      current.add(skillName);
      await _ref('users/$userId').update({field: current});
    }
  }

  @override
  Future<void> removeUserSkill({
    required int userId,
    required String skillName,
    required String relationType,
  }) async {
    final doc = await _getDocMap('users', userId);
    final field = relationType == 'offer' ? 'skills_offer' : 'skills_learn';
    final current = List<String>.from(doc?[field] ?? []);
    current.remove(skillName);
    await _ref('users/$userId').update({field: current});
  }

  @override
  Future<List<String>> getRecentSearches(int userId) async {
    if (userId <= 0) return RecentSearchCookie.getAll(userId);
    await RtdbSeeder.ensureSeeded();
    final snap = await _ref('recent_searches/$userId').get();
    if (!snap.exists || snap.value == null) return [];
    final raw = snap.value;
    if (raw is List) {
      return raw.whereType<String>().toList();
    }
    if (raw is Map) {
      return raw.values.map((e) => e.toString()).toList();
    }
    return [];
  }

  @override
  Future<void> saveRecentSearch(int userId, String queryText) async {
    final trimmed = queryText.trim();
    if (trimmed.isEmpty) return;
    if (userId <= 0) {
      await RecentSearchCookie.save(userId, trimmed);
      return;
    }
    final current = await getRecentSearches(userId);
    current.removeWhere((e) => e.toLowerCase() == trimmed.toLowerCase());
    current.insert(0, trimmed);
    final limited = current.take(8).toList();
    await _ref('recent_searches/$userId').set(limited);
  }

  @override
  Future<void> clearRecentSearches(int userId, {String? queryText}) async {
    if (userId <= 0) {
      await RecentSearchCookie.clear(userId, queryText: queryText);
      return;
    }
    if (queryText == null) {
      await _ref('recent_searches/$userId').remove();
    } else {
      final current = await getRecentSearches(userId);
      current.removeWhere((e) => e.toLowerCase() == queryText.trim().toLowerCase());
      await _ref('recent_searches/$userId').set(current);
    }
  }
}

class RtdbSwapRepository implements SwapRepository {
  @override
  Future<List<SwapRequestModel>> getSwaps({
    int? userId,
    String direction = 'all',
    String? status,
    bool all = false,
  }) async {
    final raw = await _getNodeMaps('swap_requests');
    var list = raw.map(SwapRequestModel.fromMap).toList();
    if (!all && userId != null) {
      if (direction == 'sent' || direction == 'outgoing') {
        list = list.where((s) => s.senderId == userId).toList();
      } else if (direction == 'received' || direction == 'incoming') {
        list = list.where((s) => s.recipientId == userId).toList();
      } else {
        list = list
            .where((s) => s.senderId == userId || s.recipientId == userId)
            .toList();
      }
    }
    if (status != null && status.isNotEmpty && status != 'All') {
      list = list
          .where((s) => s.status.toLowerCase() == status.toLowerCase())
          .toList();
    }
    list.sort((a, b) => b.id.compareTo(a.id));
    return list;
  }

  @override
  Future<SwapRequestModel> createSwap({
    required int senderId,
    required int recipientId,
    required String offeredSkill,
    required String wantedSkill,
    String personalNote = '',
  }) async {
    if (senderId == recipientId) {
      throw Exception('You cannot send a swap request to yourself.');
    }
    final id = await _nextId('swap_requests');
    final senderDoc = await _getDocMap('users', senderId);
    final recipientDoc = await _getDocMap('users', recipientId);
    final senderName = (senderDoc?['name'] ?? 'User $senderId').toString();
    final recipientName = (recipientDoc?['name'] ?? 'User $recipientId').toString();

    final data = {
      'id': id,
      'uid': 'swp_$id',
      'sender_id': senderId,
      'sender_name': senderName,
      'sender_title': senderDoc?['title'] ?? 'SkillSwap Member',
      'sender_rating': (senderDoc?['rating'] as num?)?.toDouble() ?? 5.0,
      'recipient_id': recipientId,
      'recipient_name': recipientName,
      'recipient_title': recipientDoc?['title'] ?? 'SkillSwap Member',
      'recipient_rating': (recipientDoc?['rating'] as num?)?.toDouble() ?? 5.0,
      'offered_skill': offeredSkill,
      'wanted_skill': wantedSkill,
      'personal_note': personalNote,
      'status': 'Pending',
      'created_at': DateTime.now().toIso8601String(),
    };
    await _ref('swap_requests/$id').set(data);
    await _logActivity(
      actorUserId: senderId,
      type: 'swap',
      title: 'New swap request',
      subtitle: '$offeredSkill ↔ $wantedSkill',
      details: '$senderName requested a swap with $recipientName',
    );
    return SwapRequestModel.fromMap(data);
  }

  @override
  Future<SwapRequestModel> updateSwap({
    required int id,
    String? status,
    String? offeredSkill,
    String? wantedSkill,
    String? personalNote,
  }) async {
    final existing = await _getDocMap('swap_requests', id);
    final updates = <String, dynamic>{};
    if (status != null) updates['status'] = status;
    if (offeredSkill != null) updates['offered_skill'] = offeredSkill;
    if (wantedSkill != null) updates['wanted_skill'] = wantedSkill;
    if (personalNote != null) updates['personal_note'] = personalNote;
    await _ref('swap_requests/$id').update(updates);

    if (status != null && existing != null && existing['status'] != status) {
      final senderId = (existing['sender_id'] as num?)?.toInt() ?? 0;
      final recipientId = (existing['recipient_id'] as num?)?.toInt() ?? 0;
      if (status == 'Completed') {
        for (final uid in [senderId, recipientId]) {
          if (uid > 0) {
            final uDoc = await _getDocMap('users', uid);
            final currentSwaps = (uDoc?['swaps_count'] as num?)?.toInt() ?? 0;
            await _ref('users/$uid').update({'swaps_count': currentSwaps + 1});
          }
        }
      }
      await _logActivity(
        actorUserId: recipientId > 0 ? recipientId : null,
        type: 'swap',
        title: 'Swap $status',
        subtitle: '${existing['offered_skill']} ↔ ${existing['wanted_skill']}',
      );
    }

    return SwapRequestModel.fromMap((await _getDocMap('swap_requests', id))!);
  }

  @override
  Future<void> deleteSwap(int id) async {
    await _ref('swap_requests/$id').remove();
  }
}

class RtdbSessionRepository implements SessionRepository {
  @override
  Future<List<SessionModel>> getSessions({
    int? userId,
    String? month,
    String? status,
    bool all = false,
  }) async {
    final raw = await _getNodeMaps('sessions');
    var list = raw.map(SessionModel.fromMap).toList();
    if (!all && userId != null) {
      list = list
          .where((s) => s.hostUserId == userId || s.guestUserId == userId)
          .toList();
    }
    if (status != null && status.isNotEmpty && status != 'All') {
      list = list
          .where((s) => s.status.toLowerCase() == status.toLowerCase())
          .toList();
    }
    if (month != null && month.isNotEmpty) {
      list = list.where((s) {
        final ym =
            '${s.sessionDate.year}-${s.sessionDate.month.toString().padLeft(2, '0')}';
        return ym == month;
      }).toList();
    }
    list.sort((a, b) => a.sessionDate.compareTo(b.sessionDate));
    return list;
  }

  @override
  Future<SessionModel> getSessionDetails(int sessionId) async {
    final doc = await _getDocMap('sessions', sessionId);
    if (doc == null) throw Exception('Session not found');
    final allMsgs = await _getNodeMaps('session_messages');
    final msgs = allMsgs
        .where((m) => (m['session_id'] as num?)?.toInt() == sessionId)
        .toList()
      ..sort((a, b) => ((a['id'] as num?) ?? 0).compareTo((b['id'] as num?) ?? 0));
    doc['messages'] = msgs;
    return SessionModel.fromMap(doc);
  }

  @override
  Future<SessionModel> createSession({
    int? swapRequestId,
    required int hostUserId,
    required int guestUserId,
    required String title,
    required DateTime sessionDate,
    required String startTime,
    required String timeRange,
    int durationMinutes = 90,
    String platform = 'Jitsi Meet',
    String notes = '',
    String highlightColorHex = '#7555F6',
    String? meetingRoom,
  }) async {
    final id = await _nextId('sessions');
    final hostDoc = await _getDocMap('users', hostUserId);
    final guestDoc = await _getDocMap('users', guestUserId);
    final room = (meetingRoom != null && meetingRoom.trim().isNotEmpty)
        ? meetingRoom.trim()
        : 'skillswap-session-$id';
    final data = {
      'id': id,
      'uid': 'ses_$id',
      'swap_request_id': swapRequestId,
      'host_user_id': hostUserId,
      'host_name': hostDoc?['name'] ?? 'Host',
      'host_title': hostDoc?['title'] ?? 'SkillSwap Member',
      'guest_user_id': guestUserId,
      'guest_name': guestDoc?['name'] ?? 'Guest',
      'guest_title': guestDoc?['title'] ?? 'SkillSwap Member',
      'title': title,
      'session_date': sessionDate.toIso8601String(),
      'start_time': startTime,
      'time_range': timeRange,
      'duration_minutes': durationMinutes,
      'platform': platform,
      'status': 'Confirmed',
      'notes': notes,
      'highlight_color_hex': highlightColorHex,
      'meeting_room': room,
      'meeting_url': 'https://meet.jit.si/$room',
      'call_status': 'Idle',
      'created_at': DateTime.now().toIso8601String(),
    };
    await _ref('sessions/$id').set(data);
    await _logActivity(
      actorUserId: hostUserId,
      type: 'swap',
      title: 'Session scheduled',
      subtitle: title,
      details: 'With ${guestDoc?['name'] ?? 'Participant'} on $platform',
    );
    return SessionModel.fromMap(data);
  }

  @override
  Future<SessionModel> updateSession({
    required int id,
    String? title,
    DateTime? sessionDate,
    String? startTime,
    String? timeRange,
    int? durationMinutes,
    String? platform,
    String? status,
    String? notes,
    String? meetingRoom,
  }) async {
    final updates = <String, dynamic>{};
    if (title != null) updates['title'] = title;
    if (sessionDate != null) updates['session_date'] = sessionDate.toIso8601String();
    if (startTime != null) updates['start_time'] = startTime;
    if (timeRange != null) updates['time_range'] = timeRange;
    if (durationMinutes != null) updates['duration_minutes'] = durationMinutes;
    if (platform != null) updates['platform'] = platform;
    if (status != null) updates['status'] = status;
    if (notes != null) updates['notes'] = notes;
    if (meetingRoom != null && meetingRoom.trim().isNotEmpty) {
      final room = meetingRoom.trim();
      updates['meeting_room'] = room;
      updates['meeting_url'] = 'https://meet.jit.si/$room';
    }
    await _ref('sessions/$id').update(updates);
    return SessionModel.fromMap((await _getDocMap('sessions', id))!);
  }

  @override
  Future<void> deleteSession(int id) async {
    await _ref('sessions/$id').remove();
  }

  @override
  Future<SessionMessageModel> sendSessionMessage({
    required int sessionId,
    required int senderUserId,
    required String message,
  }) async {
    final id = await _nextId('session_messages');
    final uDoc = await _getDocMap('users', senderUserId);
    final data = {
      'id': id,
      'session_id': sessionId,
      'sender_user_id': senderUserId,
      'sender_name': uDoc?['name'] ?? 'User',
      'message': message,
      'created_at': DateTime.now().toIso8601String(),
    };
    await _ref('session_messages/$id').set(data);
    return SessionMessageModel.fromMap(data);
  }

  @override
  Future<String> ensureMeetingRoom(int sessionId) async {
    final doc = await _getDocMap('sessions', sessionId);
    final existing = (doc?['meeting_room'] ?? '').toString().trim();
    if (existing.isNotEmpty) return existing;
    final room = 'skillswap-session-$sessionId';
    await _ref('sessions/$sessionId').update({
      'meeting_room': room,
      'meeting_url': 'https://meet.jit.si/$room',
      if ((doc?['call_status'] ?? '').toString().isEmpty) 'call_status': 'Idle',
    });
    return room;
  }

  @override
  Stream<SessionModel> watchSession(int sessionId) {
    return _ref('sessions/$sessionId').onValue.map((event) {
      final raw = event.snapshot.value;
      if (raw is Map) {
        return SessionModel.fromMap(_toMap(raw));
      }
      return SessionModel.fromMap({'id': sessionId});
    });
  }

  @override
  Stream<List<SessionMessageModel>> watchSessionMessages(int sessionId) {
    return _ref('session_messages').onValue.map((event) {
      final allMsgs = _extractMaps(event.snapshot.value);
      final filtered = allMsgs
          .where((m) => (m['session_id'] as num?)?.toInt() == sessionId)
          .toList()
        ..sort((a, b) => ((a['id'] as num?) ?? 0).compareTo((b['id'] as num?) ?? 0));
      return filtered.map(SessionMessageModel.fromMap).toList();
    });
  }

  @override
  Future<void> updateMeetingState({
    required int sessionId,
    String? callStatus,
    int? userId,
    String? userName,
    bool? isJoined,
    bool? isMuted,
    bool? isVideoOn,
  }) async {
    final now = DateTime.now().toIso8601String();
    final updates = <String, dynamic>{};
    if (callStatus != null) {
      updates['call_status'] = callStatus;
      if (callStatus == 'Live') {
        final doc = await _getDocMap('sessions', sessionId);
        if ((doc?['call_started_at'] ?? '').toString().isEmpty) {
          updates['call_started_at'] = now;
        }
        updates['call_ended_at'] = '';
      } else if (callStatus == 'Ended') {
        updates['call_ended_at'] = now;
      }
    }
    if (updates.isNotEmpty) {
      await _ref('sessions/$sessionId').update(updates);
    }
    if (userId != null && userId > 0) {
      final participantUpdates = <String, dynamic>{
        'user_id': userId,
        if (userName != null) 'name': userName,
        if (isJoined != null) 'joined': isJoined,
        if (isMuted != null) 'muted': isMuted,
        if (isVideoOn != null) 'video_on': isVideoOn,
        'updated_at': now,
      };
      await _ref('sessions/$sessionId/participants/$userId').update(participantUpdates);
    }
  }
}

class RtdbAdminRepository implements AdminRepository {
  @override
  Future<AdminDashboardData> getDashboard() async {
    final users = await _getNodeMaps('users');
    final swaps = await _getNodeMaps('swap_requests');
    final skills = await _getNodeMaps('skills');
    final cats = await _getNodeMaps('categories');
    final sessions = await _getNodeMaps('sessions');
    final logsRaw = await _getNodeMaps('activity_logs');
    final annRaw = await _getNodeMaps('announcements');
    final settings = await getSettings();

    final nonAdminUsers = users
        .where((u) => (u['role'] ?? '').toString().toLowerCase() != 'admin')
        .toList();
    final todayPrefix = DateTime.now().toIso8601String().split('T').first;

    final totalUsers = nonAdminUsers.length;
    final totalMentors = nonAdminUsers
        .where((u) =>
            (u['role'] ?? '').toString().toLowerCase().contains('mentor') &&
            (u['status'] ?? 'Active') == 'Active')
        .length;
    final activeToday = nonAdminUsers.where((u) => u['is_online'] == true).length;
    final newSignups = nonAdminUsers
        .where((u) => (u['created_at'] ?? '').toString().startsWith(todayPrefix))
        .length;
    final activeSwaps = swaps
        .where((d) => ['Pending', 'Accepted'].contains(d['status']))
        .length;
    final pendingSkills =
        skills.where((d) => d['approval_status'] == 'Pending').length;
    final activeCategories = cats.where((c) => c['is_active'] == true).length;
    final activeSessions =
        sessions.where((s) => s['status'] != 'Cancelled').length;

    final recentLogs = logsRaw.map(ActivityLogModel.fromMap).toList()
      ..sort((a, b) => b.id.compareTo(a.id));

    final announcements = annRaw.map(AnnouncementModel.fromMap).toList()
      ..sort((a, b) => b.id.compareTo(a.id));

    return AdminDashboardData(
      stats: AdminStats(
        totalUsers: totalUsers,
        activeSwaps: activeSwaps,
        totalMentors: totalMentors,
        newSignups: newSignups,
        activeToday: activeToday,
        pendingSkills: pendingSkills,
        totalCategories: activeCategories,
        totalSessions: activeSessions,
      ),
      recentActivities: recentLogs.take(10).toList(),
      announcements: announcements.take(5).toList(),
      settings: settings,
    );
  }

  @override
  Future<List<ActivityLogModel>> getActivityLogs({String type = 'All'}) async {
    final raw = await _getNodeMaps('activity_logs');
    var list = raw.map(ActivityLogModel.fromMap).toList();
    if (type != 'All') {
      list = list
          .where((a) => a.type.toLowerCase() == type.toLowerCase())
          .toList();
    }
    list.sort((a, b) => b.id.compareTo(a.id));
    return list;
  }

  @override
  Future<PlatformSettingsModel> getSettings() async {
    final doc = await _getDocMap('platform_settings', 1);
    if (doc == null) {
      return const PlatformSettingsModel(
        maintenanceMode: false,
        pushNotifications: true,
        emailAlerts: false,
        adminEmail: 'john@skillswap.com',
      );
    }
    return PlatformSettingsModel.fromMap(doc);
  }

  @override
  Future<PlatformSettingsModel> updateSettings(Map<String, dynamic> updates) async {
    final current = (await getSettings()).toMap();
    current.addAll(updates);
    await _ref('platform_settings/1').set(current);
    await _logActivity(
      actorUserId: 1,
      type: 'system',
      title: 'Settings updated',
      subtitle: 'Platform configuration updated by administrator',
    );
    return getSettings();
  }

  @override
  Future<AnnouncementModel> broadcastAnnouncement({
    required int adminUserId,
    required String title,
    required String message,
  }) async {
    final id = await _nextId('announcements');
    final users = await _getNodeMaps('users');
    final targetCount = users
        .where((u) =>
            (u['status'] ?? 'Active') == 'Active' &&
            (u['role'] ?? '').toString().toLowerCase() != 'admin')
        .length;
    final data = {
      'id': id,
      'admin_user_id': adminUserId,
      'title': title,
      'message': message,
      'target_count': targetCount,
      'created_at': DateTime.now().toIso8601String(),
    };
    await _ref('announcements/$id').set(data);
    await _logActivity(
      actorUserId: adminUserId,
      type: 'system',
      title: 'Announcement: $title',
      subtitle: message,
      details: 'Sent to $targetCount active users',
    );
    return AnnouncementModel.fromMap(data);
  }
}
