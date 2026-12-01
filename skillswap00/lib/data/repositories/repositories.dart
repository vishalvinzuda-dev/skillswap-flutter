import '../models/admin_models.dart';
import '../models/app_user.dart';
import '../models/category_model.dart';
import '../models/swap_session_models.dart';

/// Abstract repository contracts designed for seamless future migration
/// from temporary local MySQL/PHP backend to Firebase Auth + Cloud Firestore.

abstract class AuthRepository {
  Future<AppUser> login({
    required String email,
    required String password,
    bool requireAdmin = false,
  });

  Future<AppUser> signup({
    required String name,
    required String email,
    required String password,
    String location = '',
    String goal = 'both',
    String experienceLevel = 'Intermediate',
    List<String> interests = const [],
  });

  Future<void> resetPassword({
    required String email,
    required String newPassword,
  });

  Future<String> requestPasswordReset({required String email});

  Future<bool> verifyPasswordResetCode({
    required String email,
    required String code,
  });

  Future<void> logout(int userId);

  Future<void> changePassword({
    required int userId,
    required String currentPassword,
    required String newPassword,
    bool adminOverride = false,
  });
}

abstract class UserRepository {
  Future<AppUser> getUserById(int id);

  Future<List<AppUser>> getUsers({
    bool mentorsOnly = false,
    int? excludeUserId,
    String? status,
    String? role,
    String? query,
    String? category,
  });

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
  });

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
  });

  Future<void> deleteUser(int id);

  Future<void> reportUser({
    required int reporterId,
    required int reportedUserId,
    String reason = '',
  });

  Future<void> blockUser({
    required int userId,
    required int targetUserId,
  });
}

abstract class CategoryRepository {
  Future<List<CategoryModel>> getCategories({bool activeOnly = false, String? query});

  Future<CategoryModel> createCategory({
    required String name,
    String description = '',
    String iconKey = 'category',
    String colorHex = '#7555F6',
    bool isActive = true,
  });

  Future<CategoryModel> updateCategory({
    required int id,
    String? name,
    String? description,
    String? iconKey,
    String? colorHex,
    bool? isActive,
  });

  Future<void> deleteCategory(int id);
}

abstract class SkillRepository {
  Future<List<SkillModel>> getSkills({
    int? userId,
    int? categoryId,
    String? categoryName,
    String? approvalStatus,
    bool featuredOnly = false,
    String? query,
  });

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
  });

  Future<SkillModel> updateSkill({
    required int id,
    int? categoryId,
    String? title,
    String? description,
    String? level,
    String? sessionsFormat,
    String? approvalStatus,
    bool? isFeatured,
  });

  Future<void> deleteSkill(int id);

  Future<bool> toggleBookmark({
    required int userId,
    required String skillName,
    int? skillId,
  });

  Future<void> addUserSkill({
    required int userId,
    required String skillName,
    required String relationType,
  });

  Future<void> removeUserSkill({
    required int userId,
    required String skillName,
    required String relationType,
  });

  Future<List<String>> getRecentSearches(int userId);
  Future<void> saveRecentSearch(int userId, String queryText);
  Future<void> clearRecentSearches(int userId, {String? queryText});
}

abstract class SwapRepository {
  Future<List<SwapRequestModel>> getSwaps({
    int? userId,
    String direction = 'all',
    String? status,
    bool all = false,
  });

  Future<SwapRequestModel> createSwap({
    required int senderId,
    required int recipientId,
    required String offeredSkill,
    required String wantedSkill,
    String personalNote = '',
  });

  Future<SwapRequestModel> updateSwap({
    required int id,
    String? status,
    String? offeredSkill,
    String? wantedSkill,
    String? personalNote,
  });

  Future<void> deleteSwap(int id);
}

abstract class SessionRepository {
  Future<List<SessionModel>> getSessions({
    int? userId,
    String? month,
    String? status,
    bool all = false,
  });

  Future<SessionModel> getSessionDetails(int sessionId);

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
  });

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
  });

  Future<void> deleteSession(int id);

  Future<SessionMessageModel> sendSessionMessage({
    required int sessionId,
    required int senderUserId,
    required String message,
  });

  Future<String> ensureMeetingRoom(int sessionId);

  Stream<SessionModel> watchSession(int sessionId);

  Stream<List<SessionMessageModel>> watchSessionMessages(int sessionId);

  Future<void> updateMeetingState({
    required int sessionId,
    String? callStatus,
    int? userId,
    String? userName,
    bool? isJoined,
    bool? isMuted,
    bool? isVideoOn,
  });
}

abstract class AdminRepository {
  Future<AdminDashboardData> getDashboard();
  Future<List<ActivityLogModel>> getActivityLogs({String type = 'All'});
  Future<PlatformSettingsModel> getSettings();
  Future<PlatformSettingsModel> updateSettings(Map<String, dynamic> updates);
  Future<AnnouncementModel> broadcastAnnouncement({
    required int adminUserId,
    required String title,
    required String message,
  });
}
