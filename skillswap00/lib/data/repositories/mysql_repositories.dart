import '../models/admin_models.dart';
import '../models/app_user.dart';
import '../models/category_model.dart';
import '../models/swap_session_models.dart';
import '../services/api_client.dart';
import 'repositories.dart';

class MySqlAuthRepository implements AuthRepository {
  final ApiClient api;
  const MySqlAuthRepository(this.api);

  @override
  Future<AppUser> login({
    required String email,
    required String password,
    bool requireAdmin = false,
  }) async {
    final data = await api.post(
      'auth.php',
      query: {'action': 'login'},
      body: {
        'email': email,
        'password': password,
        'require_admin': requireAdmin,
      },
    );
    return AppUser.fromMap(Map<String, dynamic>.from(data['user'] as Map));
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
    final data = await api.post(
      'auth.php',
      query: {'action': 'signup'},
      body: {
        'name': name,
        'email': email,
        'password': password,
        'location': location,
        'goal': goal,
        'experience_level': experienceLevel,
        'interests': interests,
      },
    );
    return AppUser.fromMap(Map<String, dynamic>.from(data['user'] as Map));
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String newPassword,
  }) async {
    await api.post(
      'auth.php',
      query: {'action': 'reset_password'},
      body: {'email': email, 'new_password': newPassword},
    );
  }

  @override
  Future<void> changePassword({
    required int userId,
    required String currentPassword,
    required String newPassword,
    bool adminOverride = false,
  }) async {
    await api.post(
      'auth.php',
      query: {'action': 'change_password'},
      body: {
        'user_id': userId,
        'current_password': currentPassword,
        'new_password': newPassword,
        'admin_override': adminOverride,
      },
    );
  }
}

class MySqlUserRepository implements UserRepository {
  final ApiClient api;
  const MySqlUserRepository(this.api);

  @override
  Future<AppUser> getUserById(int id) async {
    final data = await api.get('users.php', query: {'id': id});
    return AppUser.fromMap(Map<String, dynamic>.from(data as Map));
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
    final data = await api.get('users.php', query: {
      if (mentorsOnly) 'mentors_only': '1',
      'exclude_user_id': ?excludeUserId,
      if (status != null && status.isNotEmpty) 'status': status,
      if (role != null && role.isNotEmpty) 'role': role,
      if (query != null && query.isNotEmpty) 'q': query,
      if (category != null && category.isNotEmpty) 'category': category,
    });
    return (data as List)
        .map((e) => AppUser.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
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
    final data = await api.post('users.php', body: {
      'name': name,
      'email': email,
      'password': password,
      'role': role,
      'title': title,
      'location': location,
      'bio': bio,
      'status': status,
      'skills_offer': skillsOffer,
      'skills_learn': skillsLearn,
    });
    return AppUser.fromMap(Map<String, dynamic>.from(data as Map));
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
    final body = <String, dynamic>{'id': id};
    if (name != null) body['name'] = name;
    if (role != null) body['role'] = role;
    if (title != null) body['title'] = title;
    if (bio != null) body['bio'] = bio;
    if (location != null) body['location'] = location;
    if (avatarColorHex != null) body['avatar_color'] = avatarColorHex;
    if (status != null) body['status'] = status;
    if (isVerified != null) body['is_verified'] = isVerified;
    if (skillsOffer != null) body['skills_offer'] = skillsOffer;
    if (skillsLearn != null) body['skills_learn'] = skillsLearn;

    final data = await api.put('users.php', body: body);
    return AppUser.fromMap(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<void> deleteUser(int id) async {
    await api.delete('users.php', query: {'id': id});
  }
}

class MySqlCategoryRepository implements CategoryRepository {
  final ApiClient api;
  const MySqlCategoryRepository(this.api);

  @override
  Future<List<CategoryModel>> getCategories({bool activeOnly = false, String? query}) async {
    final data = await api.get('categories.php', query: {
      if (activeOnly) 'active_only': '1',
      if (query != null && query.isNotEmpty) 'q': query,
    });
    return (data as List)
        .map((e) => CategoryModel.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  @override
  Future<CategoryModel> createCategory({
    required String name,
    String description = '',
    String iconKey = 'category',
    String colorHex = '#7555F6',
    bool isActive = true,
  }) async {
    final data = await api.post('categories.php', body: {
      'name': name,
      'description': description,
      'icon_key': iconKey,
      'color_hex': colorHex,
      'is_active': isActive,
    });
    return CategoryModel.fromMap(Map<String, dynamic>.from(data as Map));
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
    final body = <String, dynamic>{'id': id};
    if (name != null) body['name'] = name;
    if (description != null) body['description'] = description;
    if (iconKey != null) body['icon_key'] = iconKey;
    if (colorHex != null) body['color_hex'] = colorHex;
    if (isActive != null) body['is_active'] = isActive;

    final data = await api.put('categories.php', body: body);
    return CategoryModel.fromMap(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<void> deleteCategory(int id) async {
    await api.delete('categories.php', query: {'id': id});
  }
}

class MySqlSkillRepository implements SkillRepository {
  final ApiClient api;
  const MySqlSkillRepository(this.api);

  @override
  Future<List<SkillModel>> getSkills({
    int? userId,
    int? categoryId,
    String? categoryName,
    String? approvalStatus,
    bool featuredOnly = false,
    String? query,
  }) async {
    final data = await api.get('skills.php', query: {
      'user_id': ?userId,
      'category_id': ?categoryId,
      if (categoryName != null && categoryName.isNotEmpty) 'category_name': categoryName,
      if (approvalStatus != null && approvalStatus.isNotEmpty) 'status': approvalStatus,
      if (featuredOnly) 'featured_only': '1',
      if (query != null && query.isNotEmpty) 'q': query,
    });
    return (data as List)
        .map((e) => SkillModel.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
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
    final data = await api.post('skills.php', body: {
      'category_id': categoryId,
      'title': title,
      'description': description,
      'level': level,
      'sessions_format': sessionsFormat,
      'icon_key': iconKey,
      'tag_label': tagLabel,
      'requested_by_user_id': ?requestedByUserId,
      'approval_status': approvalStatus,
      'is_featured': isFeatured,
    });
    return SkillModel.fromMap(Map<String, dynamic>.from(data as Map));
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
    final body = <String, dynamic>{'id': id};
    if (categoryId != null) body['category_id'] = categoryId;
    if (title != null) body['title'] = title;
    if (description != null) body['description'] = description;
    if (level != null) body['level'] = level;
    if (sessionsFormat != null) body['sessions_format'] = sessionsFormat;
    if (approvalStatus != null) body['approval_status'] = approvalStatus;
    if (isFeatured != null) body['is_featured'] = isFeatured;

    final data = await api.put('skills.php', body: body);
    return SkillModel.fromMap(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<void> deleteSkill(int id) async {
    await api.delete('skills.php', query: {'id': id});
  }

  @override
  Future<bool> toggleBookmark({
    required int userId,
    required String skillName,
    int? skillId,
  }) async {
    final data = await api.post(
      'skills.php',
      query: {'action': 'toggle_bookmark'},
      body: {
        'user_id': userId,
        'skill_name': skillName,
        'skill_id': ?skillId,
      },
    );
    return data['bookmarked'] == true;
  }

  @override
  Future<void> addUserSkill({
    required int userId,
    required String skillName,
    required String relationType,
  }) async {
    await api.post(
      'skills.php',
      query: {'action': 'add_user_skill'},
      body: {
        'user_id': userId,
        'skill_name': skillName,
        'relation_type': relationType,
      },
    );
  }

  @override
  Future<void> removeUserSkill({
    required int userId,
    required String skillName,
    required String relationType,
  }) async {
    await api.delete('skills.php', query: {
      'action': 'remove_user_skill',
      'user_id': userId,
      'skill_name': skillName,
      'relation_type': relationType,
    });
  }

  @override
  Future<List<String>> getRecentSearches(int userId) async {
    final data = await api.get('searches.php', query: {'user_id': userId});
    return List<String>.from((data as List?) ?? const []);
  }

  @override
  Future<void> saveRecentSearch(int userId, String queryText) async {
    await api.post('searches.php', body: {'user_id': userId, 'query_text': queryText});
  }

  @override
  Future<void> clearRecentSearches(int userId, {String? queryText}) async {
    await api.delete('searches.php', query: {
      'user_id': userId,
      if (queryText != null && queryText.isNotEmpty) 'query_text': queryText,
    });
  }
}

class MySqlSwapRepository implements SwapRepository {
  final ApiClient api;
  const MySqlSwapRepository(this.api);

  @override
  Future<List<SwapRequestModel>> getSwaps({
    int? userId,
    String direction = 'all',
    String? status,
    bool all = false,
  }) async {
    final data = await api.get('swaps.php', query: {
      'user_id': ?userId,
      'direction': direction,
      if (status != null && status.isNotEmpty) 'status': status,
      if (all) 'all': '1',
    });
    return (data as List)
        .map((e) => SwapRequestModel.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  @override
  Future<SwapRequestModel> createSwap({
    required int senderId,
    required int recipientId,
    required String offeredSkill,
    required String wantedSkill,
    String personalNote = '',
  }) async {
    final data = await api.post('swaps.php', body: {
      'sender_id': senderId,
      'recipient_id': recipientId,
      'offered_skill': offeredSkill,
      'wanted_skill': wantedSkill,
      'personal_note': personalNote,
    });
    return SwapRequestModel.fromMap(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<SwapRequestModel> updateSwap({
    required int id,
    String? status,
    String? offeredSkill,
    String? wantedSkill,
    String? personalNote,
  }) async {
    final body = <String, dynamic>{'id': id};
    if (status != null) body['status'] = status;
    if (offeredSkill != null) body['offered_skill'] = offeredSkill;
    if (wantedSkill != null) body['wanted_skill'] = wantedSkill;
    if (personalNote != null) body['personal_note'] = personalNote;

    final data = await api.put('swaps.php', body: body);
    return SwapRequestModel.fromMap(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<void> deleteSwap(int id) async {
    await api.delete('swaps.php', query: {'id': id});
  }
}

class MySqlSessionRepository implements SessionRepository {
  final ApiClient api;
  const MySqlSessionRepository(this.api);

  @override
  Future<List<SessionModel>> getSessions({
    int? userId,
    String? month,
    String? status,
    bool all = false,
  }) async {
    final data = await api.get('sessions.php', query: {
      'user_id': ?userId,
      if (month != null && month.isNotEmpty) 'month': month,
      if (status != null && status.isNotEmpty) 'status': status,
      if (all) 'all': '1',
    });
    return (data as List)
        .map((e) => SessionModel.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  @override
  Future<SessionModel> getSessionDetails(int sessionId) async {
    final data = await api.get('sessions.php', query: {'session_id': sessionId});
    return SessionModel.fromMap(Map<String, dynamic>.from(data as Map));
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
    final dateStr =
        '${sessionDate.year.toString().padLeft(4, '0')}-${sessionDate.month.toString().padLeft(2, '0')}-${sessionDate.day.toString().padLeft(2, '0')}';
    final data = await api.post('sessions.php', body: {
      'swap_request_id': ?swapRequestId,
      'host_user_id': hostUserId,
      'guest_user_id': guestUserId,
      'title': title,
      'session_date': dateStr,
      'start_time': startTime,
      'time_range': timeRange,
      'duration_minutes': durationMinutes,
      'platform': platform,
      'notes': notes,
      'highlight_color_hex': highlightColorHex,
    });
    return SessionModel.fromMap(Map<String, dynamic>.from(data as Map));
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
    final body = <String, dynamic>{'id': id};
    if (title != null) body['title'] = title;
    if (sessionDate != null) {
      body['session_date'] =
          '${sessionDate.year.toString().padLeft(4, '0')}-${sessionDate.month.toString().padLeft(2, '0')}-${sessionDate.day.toString().padLeft(2, '0')}';
    }
    if (startTime != null) body['start_time'] = startTime;
    if (timeRange != null) body['time_range'] = timeRange;
    if (durationMinutes != null) body['duration_minutes'] = durationMinutes;
    if (platform != null) body['platform'] = platform;
    if (status != null) body['status'] = status;
    if (notes != null) body['notes'] = notes;

    final data = await api.put('sessions.php', body: body);
    return SessionModel.fromMap(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<void> deleteSession(int id) async {
    await api.delete('sessions.php', query: {'id': id});
  }

  @override
  Future<SessionMessageModel> sendSessionMessage({
    required int sessionId,
    required int senderUserId,
    required String message,
  }) async {
    final data = await api.post(
      'sessions.php',
      query: {'action': 'send_message'},
      body: {
        'session_id': sessionId,
        'sender_user_id': senderUserId,
        'message': message,
      },
    );
    return SessionMessageModel.fromMap(Map<String, dynamic>.from(data as Map));
  }
}

class MySqlAdminRepository implements AdminRepository {
  final ApiClient api;
  const MySqlAdminRepository(this.api);

  @override
  Future<AdminDashboardData> getDashboard() async {
    final data = await api.get('admin.php', query: {'action': 'dashboard'});
    return AdminDashboardData.fromMap(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<List<ActivityLogModel>> getActivityLogs({String type = 'All'}) async {
    final data = await api.get('admin.php', query: {
      'action': 'activity_logs',
      'type': type,
    });
    return (data as List)
        .map((e) => ActivityLogModel.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  @override
  Future<PlatformSettingsModel> getSettings() async {
    final data = await api.get('admin.php', query: {'action': 'settings'});
    return PlatformSettingsModel.fromMap(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<PlatformSettingsModel> updateSettings(Map<String, dynamic> updates) async {
    final data = await api.put(
      'admin.php',
      query: {'action': 'settings'},
      body: updates,
    );
    return PlatformSettingsModel.fromMap(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<AnnouncementModel> broadcastAnnouncement({
    required int adminUserId,
    required String title,
    required String message,
  }) async {
    final data = await api.post(
      'admin.php',
      query: {'action': 'broadcast'},
      body: {
        'admin_user_id': adminUserId,
        'title': title,
        'message': message,
      },
    );
    return AnnouncementModel.fromMap(Map<String, dynamic>.from(data as Map));
  }
}
