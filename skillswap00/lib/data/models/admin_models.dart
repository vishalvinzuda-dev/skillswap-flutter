import 'package:flutter/material.dart';
import 'app_user.dart';

class AdminStats {
  final int totalUsers;
  final int activeSwaps;
  final int totalMentors;
  final int newSignups;
  final int activeToday;
  final int pendingSkills;
  final int totalCategories;
  final int totalSessions;

  const AdminStats({
    required this.totalUsers,
    required this.activeSwaps,
    required this.totalMentors,
    required this.newSignups,
    required this.activeToday,
    required this.pendingSkills,
    required this.totalCategories,
    required this.totalSessions,
  });

  factory AdminStats.fromMap(Map<String, dynamic> map) {
    return AdminStats(
      totalUsers: (map['total_users'] as num?)?.toInt() ?? 0,
      activeSwaps: (map['active_swaps'] as num?)?.toInt() ?? 0,
      totalMentors: (map['total_mentors'] as num?)?.toInt() ?? 0,
      newSignups: (map['new_signups'] as num?)?.toInt() ?? 0,
      activeToday: (map['active_today'] as num?)?.toInt() ?? 0,
      pendingSkills: (map['pending_skills'] as num?)?.toInt() ?? 0,
      totalCategories: (map['total_categories'] as num?)?.toInt() ?? 0,
      totalSessions: (map['total_sessions'] as num?)?.toInt() ?? 0,
    );
  }
}

class ActivityLogModel {
  final int id;
  final int? actorUserId;
  final String type;
  final String title;
  final String subtitle;
  final String details;
  final String createdAt;

  const ActivityLogModel({
    required this.id,
    required this.actorUserId,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.details,
    required this.createdAt,
  });

  String get timeAgo => DataVisualMapper.formatRelativeTime(createdAt);

  IconData get icon {
    switch (type) {
      case 'user':
        return Icons.person_add_rounded;
      case 'skill':
        return Icons.verified_rounded;
      case 'swap':
        return Icons.handshake_rounded;
      default:
        return Icons.settings_suggest_rounded;
    }
  }

  Color get bgColor {
    switch (type) {
      case 'user':
        return const Color(0xFFDCFCE7);
      case 'skill':
        return const Color(0xFFE0F2FE);
      case 'swap':
        return const Color(0xFFF3E8FF);
      default:
        return const Color(0xFFFEF3C7);
    }
  }

  factory ActivityLogModel.fromMap(Map<String, dynamic> map) {
    return ActivityLogModel(
      id: (map['id'] as num?)?.toInt() ?? 0,
      actorUserId: (map['actor_user_id'] as num?)?.toInt(),
      type: (map['activity_type'] ?? 'system').toString(),
      title: (map['title'] ?? '').toString(),
      subtitle: (map['subtitle'] ?? '').toString(),
      details: (map['details'] ?? '').toString(),
      createdAt: (map['created_at'] ?? '').toString(),
    );
  }
}

class PlatformSettingsModel {
  final bool maintenanceMode;
  final bool pushNotifications;
  final bool emailAlerts;
  final String adminEmail;

  const PlatformSettingsModel({
    required this.maintenanceMode,
    required this.pushNotifications,
    required this.emailAlerts,
    required this.adminEmail,
  });

  factory PlatformSettingsModel.fromMap(Map<String, dynamic> map) {
    return PlatformSettingsModel(
      maintenanceMode: map['maintenance_mode'] == true || map['maintenance_mode'] == 'true',
      pushNotifications: map['push_notifications'] == true || map['push_notifications'] == 'true',
      emailAlerts: map['email_alerts'] == true || map['email_alerts'] == 'true',
      adminEmail: (map['admin_email'] ?? 'john@skillswap.com').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'maintenance_mode': maintenanceMode,
        'push_notifications': pushNotifications,
        'email_alerts': emailAlerts,
        'admin_email': adminEmail,
      };
}

class AnnouncementModel {
  final int id;
  final String title;
  final String message;
  final int targetCount;
  final String createdAt;

  const AnnouncementModel({
    required this.id,
    required this.title,
    required this.message,
    required this.targetCount,
    required this.createdAt,
  });

  factory AnnouncementModel.fromMap(Map<String, dynamic> map) {
    return AnnouncementModel(
      id: (map['id'] as num?)?.toInt() ?? 0,
      title: (map['title'] ?? '').toString(),
      message: (map['message'] ?? '').toString(),
      targetCount: (map['target_count'] as num?)?.toInt() ?? 0,
      createdAt: (map['created_at'] ?? '').toString(),
    );
  }
}

class AdminDashboardData {
  final AdminStats stats;
  final List<ActivityLogModel> recentActivities;
  final List<AnnouncementModel> announcements;
  final PlatformSettingsModel settings;

  const AdminDashboardData({
    required this.stats,
    required this.recentActivities,
    required this.announcements,
    required this.settings,
  });

  factory AdminDashboardData.fromMap(Map<String, dynamic> map) {
    final rawLogs = (map['recent_activities'] as List?) ?? const [];
    final rawAnn = (map['announcements'] as List?) ?? const [];
    return AdminDashboardData(
      stats: AdminStats.fromMap(Map<String, dynamic>.from((map['stats'] as Map?) ?? {})),
      recentActivities: rawLogs
          .map((e) => ActivityLogModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      announcements: rawAnn
          .map((e) => AnnouncementModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      settings: PlatformSettingsModel.fromMap(
        Map<String, dynamic>.from((map['settings'] as Map?) ?? {}),
      ),
    );
  }
}
