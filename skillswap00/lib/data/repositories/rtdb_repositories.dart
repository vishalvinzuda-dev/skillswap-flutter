import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/admin_models.dart';
import '../models/app_user.dart';
import '../models/category_model.dart';
import '../models/swap_session_models.dart';
import '../services/recent_search_cookie.dart';
import 'repositories.dart';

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
      result[k] = value
          .map((e) => e is Map ? _toMap(e) : e)
          .toList();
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
  final snap = await _ref(node).get();
  return _extractMaps(snap.value);
}

Future<Map<String, dynamic>?> _getDocMap(String node, Object id) async {
  final snap = await _ref('$node/$id').get();
  if (!snap.exists || snap.value == null) return null;
  return _toMap(snap.value);
}

Future<int> _nextId(String node) async {
  final items = await _getNodeMaps(node);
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
    if (storedPass.isNotEmpty && storedPass != password) {
      throw Exception('Invalid password');
    }
    final user = AppUser.fromMap(matched);
    if (requireAdmin && !user.isAdmin) {
      throw Exception('Admin access required');
    }
    return user;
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
      'status': 'Active',
      'is_verified': false,
      'is_online': true,
      'rating': 5.0,
      'swaps_count': 0,
      'skills_offer': goal == 'learn' ? <String>[] : interests,
      'skills_learn': goal == 'teach' ? <String>[] : interests,
      'bookmarked_skills': <String>[],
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
      list = list.where((u) => u.id != excludeUserId).toList();
    }
    if (mentorsOnly) {
      list = list
          .where((u) =>
              u.role.toLowerCase().contains('mentor') || u.skillsOffer.isNotEmpty)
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
              u.title.toLowerCase().contains(c))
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
      'status': status,
      'is_verified': role.toLowerCase().contains('mentor'),
      'is_online': true,
      'rating': 5.0,
      'swaps_count': 0,
      'skills_offer': skillsOffer,
      'skills_learn': skillsLearn,
      'bookmarked_skills': <String>[],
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
    if (status != null) updates['status'] = status;
    if (isVerified != null) updates['is_verified'] = isVerified;
    if (skillsOffer != null) updates['skills_offer'] = skillsOffer;
    if (skillsLearn != null) updates['skills_learn'] = skillsLearn;

    await _ref('users/$id').update(updates);
    final updated = await _getDocMap('users', id);
    return AppUser.fromMap(updated ?? updates);
  }

  @override
  Future<void> deleteUser(int id) async {
    await _ref('users/$id').remove();
  }
}

class RtdbCategoryRepository implements CategoryRepository {
  @override
  Future<List<CategoryModel>> getCategories({
    bool activeOnly = false,
    String? query,
  }) async {
    final raw = await _getNodeMaps('categories');
    var list = raw.map(CategoryModel.fromMap).toList();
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
    final data = {
      'id': id,
      'name': name.trim(),
      'description': description.trim(),
      'icon_key': iconKey,
      'color_hex': colorHex,
      'is_active': isActive,
    };
    await _ref('categories/$id').set(data);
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
    await _ref('categories/$id').remove();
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
    var list = raw.map(SkillModel.fromMap).toList();
    if (categoryId != null) {
      list = list.where((s) => s.categoryId == categoryId).toList();
    }
    if (categoryName != null && categoryName.isNotEmpty) {
      list = list
          .where((s) =>
              s.categoryName.toLowerCase() == categoryName.toLowerCase())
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
              s.categoryName.toLowerCase().contains(q))
          .toList();
    }
    list.sort((a, b) => b.id.compareTo(a.id));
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
      'requested_by_user_id': requestedByUserId,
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
    return SkillModel.fromMap((await _getDocMap('skills', id))!);
  }

  @override
  Future<void> deleteSkill(int id) async {
    await _ref('skills/$id').remove();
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
  Future<List<String>> getRecentSearches(int userId) =>
      RecentSearchCookie.getAll(userId);

  @override
  Future<void> saveRecentSearch(int userId, String queryText) =>
      RecentSearchCookie.save(userId, queryText);

  @override
  Future<void> clearRecentSearches(int userId, {String? queryText}) =>
      RecentSearchCookie.clear(userId, queryText: queryText);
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
      if (direction == 'sent') {
        list = list.where((s) => s.senderId == userId).toList();
      } else if (direction == 'received') {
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
    final id = await _nextId('swap_requests');
    final senderDoc = await _getDocMap('users', senderId);
    final recipientDoc = await _getDocMap('users', recipientId);
    final data = {
      'id': id,
      'sender_id': senderId,
      'sender_name': senderDoc?['name'] ?? 'User $senderId',
      'recipient_id': recipientId,
      'recipient_name': recipientDoc?['name'] ?? 'User $recipientId',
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
    final updates = <String, dynamic>{};
    if (status != null) updates['status'] = status;
    if (offeredSkill != null) updates['offered_skill'] = offeredSkill;
    if (wantedSkill != null) updates['wanted_skill'] = wantedSkill;
    if (personalNote != null) updates['personal_note'] = personalNote;
    await _ref('swap_requests/$id').update(updates);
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
    String platform = 'Zoom',
    String notes = '',
    String highlightColorHex = '#7555F6',
  }) async {
    final id = await _nextId('sessions');
    final hostDoc = await _getDocMap('users', hostUserId);
    final guestDoc = await _getDocMap('users', guestUserId);
    final data = {
      'id': id,
      'swap_request_id': swapRequestId,
      'host_user_id': hostUserId,
      'host_name': hostDoc?['name'] ?? 'Host',
      'guest_user_id': guestUserId,
      'guest_name': guestDoc?['name'] ?? 'Guest',
      'title': title,
      'session_date': sessionDate.toIso8601String(),
      'start_time': startTime,
      'time_range': timeRange,
      'duration_minutes': durationMinutes,
      'platform': platform,
      'status': 'Scheduled',
      'notes': notes,
      'highlight_color_hex': highlightColorHex,
      'created_at': DateTime.now().toIso8601String(),
    };
    await _ref('sessions/$id').set(data);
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

    final totalUsers = users.length;
    final totalMentors = users
        .where((u) => (u['role'] ?? '').toString().toLowerCase().contains('mentor'))
        .length;
    final activeToday = users.where((u) => u['is_online'] == true).length;
    final activeSwaps = swaps
        .where((d) => ['Pending', 'Accepted'].contains(d['status']))
        .length;
    final pendingSkills =
        skills.where((d) => d['approval_status'] == 'Pending').length;

    final recentLogs = logsRaw.map(ActivityLogModel.fromMap).toList()
      ..sort((a, b) => b.id.compareTo(a.id));

    final announcements = annRaw.map(AnnouncementModel.fromMap).toList()
      ..sort((a, b) => b.id.compareTo(a.id));

    return AdminDashboardData(
      stats: AdminStats(
        totalUsers: totalUsers,
        activeSwaps: activeSwaps,
        totalMentors: totalMentors,
        newSignups: totalUsers,
        activeToday: activeToday,
        pendingSkills: pendingSkills,
        totalCategories: cats.length,
        totalSessions: sessions.length,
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
      return PlatformSettingsModel(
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
    await _ref('platform_settings/1').update(updates);
    return getSettings();
  }

  @override
  Future<AnnouncementModel> broadcastAnnouncement({
    required int adminUserId,
    required String title,
    required String message,
  }) async {
    final id = await _nextId('announcements');
    final data = {
      'id': id,
      'admin_user_id': adminUserId,
      'title': title,
      'message': message,
      'created_at': DateTime.now().toIso8601String(),
    };
    await _ref('announcements/$id').set(data);
    await _logActivity(
      actorUserId: adminUserId,
      type: 'system',
      title: 'Announcement: $title',
      subtitle: message,
    );
    return AnnouncementModel.fromMap(data);
  }
}
