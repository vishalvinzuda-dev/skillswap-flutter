import 'package:flutter/material.dart';

/// Shared helpers for mapping backend icon keys, hex colors, and relative timestamps
class DataVisualMapper {
  DataVisualMapper._();

  static Color parseHexColor(
    String? hex, {
    Color fallback = const Color(0xFF7555F6),
  }) {
    if (hex == null || hex.trim().isEmpty) return fallback;
    final clean = hex.trim().replaceAll('#', '');
    if (clean.length == 6) {
      final parsed = int.tryParse('FF$clean', radix: 16);
      if (parsed != null) return Color(parsed);
    } else if (clean.length == 8) {
      final parsed = int.tryParse(clean, radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return fallback;
  }

  static String toHexColor(Color color) {
    final argb = color.toARGB32();
    return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  static IconData iconFromKey(String? key) {
    switch ((key ?? '').toLowerCase()) {
      case 'palette':
        return Icons.palette_outlined;
      case 'edit':
        return Icons.edit_rounded;
      case 'code':
        return Icons.code_rounded;
      case 'campaign':
        return Icons.campaign_rounded;
      case 'trending_up':
        return Icons.trending_up_rounded;
      case 'music_note':
        return Icons.music_note_rounded;
      case 'restaurant':
        return Icons.restaurant_rounded;
      case 'translate':
        return Icons.translate_rounded;
      case 'fitness':
        return Icons.fitness_center_rounded;
      case 'camera':
        return Icons.camera_alt_outlined;
      case 'dashboard':
        return Icons.dashboard_customize_outlined;
      case 'search':
        return Icons.manage_search_rounded;
      case 'movie':
        return Icons.movie_creation_outlined;
      case 'crop':
        return Icons.crop_free_rounded;
      case 'layers':
        return Icons.layers_outlined;
      case 'terminal':
        return Icons.terminal_rounded;
      case 'hub':
        return Icons.hub_outlined;
      case 'coffee':
        return Icons.coffee_outlined;
      case 'psychology':
        return Icons.psychology_outlined;
      case 'animation':
        return Icons.animation_rounded;
      case 'handshake':
        return Icons.handshake_rounded;
      case 'warning':
        return Icons.warning_amber_rounded;
      case 'rocket':
        return Icons.rocket_launch_rounded;
      default:
        return Icons.category_rounded;
    }
  }

  static String formatRelativeTime(String? rawTimestamp) {
    if (rawTimestamp == null || rawTimestamp.trim().isEmpty) return 'Just now';
    final normalized = rawTimestamp.contains('T')
        ? rawTimestamp
        : rawTimestamp.replaceFirst(' ', 'T');
    final dt = DateTime.tryParse(normalized);
    if (dt == null) return rawTimestamp;
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }
}

/// Core user entity compatible with both MySQL REST API and future Firebase Firestore
class AppUser {
  final int id;
  final String uid;
  final String name;
  final String email;
  final String role;
  final String title;
  final String bio;
  final String location;
  final String avatarColorHex;
  final String avatarUrl;
  final String goal;
  final String experienceLevel;
  final String status;
  final bool isVerified;
  final bool isOnline;
  final double rating;
  final int swapsCount;
  final int skillsCount;
  final List<String> skillsOffer;
  final List<String> skillsLearn;
  final List<String> bookmarkedSkills;
  final List<int> blockedUserIds;
  final String createdAt;

  const AppUser({
    required this.id,
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    required this.title,
    required this.bio,
    required this.location,
    required this.avatarColorHex,
    required this.avatarUrl,
    required this.goal,
    required this.experienceLevel,
    required this.status,
    required this.isVerified,
    required this.isOnline,
    required this.rating,
    required this.swapsCount,
    required this.skillsCount,
    required this.skillsOffer,
    required this.skillsLearn,
    required this.bookmarkedSkills,
    this.blockedUserIds = const [],
    required this.createdAt,
  });

  Color get avatarColor => DataVisualMapper.parseHexColor(
    avatarColorHex,
    fallback: const Color(0xFF38BDF8),
  );
  bool get isAdmin => role.toLowerCase() == 'admin';
  String get joinedLabel =>
      'Joined ${DataVisualMapper.formatRelativeTime(createdAt)}';

  factory AppUser.fromMap(Map<String, dynamic> map) {
    final offer = List<String>.from((map['skills_offer'] as List?) ?? const []);
    final learn = List<String>.from((map['skills_learn'] as List?) ?? const []);
    final rawSkillsCount = (map['skills_count'] as num?)?.toInt() ?? 0;
    final blocked = ((map['blocked_users'] as List?) ?? const [])
        .map((e) => (e as num?)?.toInt())
        .whereType<int>()
        .toList();
    return AppUser(
      id: (map['id'] as num?)?.toInt() ?? 0,
      uid: (map['uid'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      role: (map['role'] ?? 'Learner').toString(),
      title: (map['title'] ?? 'SkillSwap Member').toString(),
      bio: (map['bio'] ?? '').toString(),
      location: (map['location'] ?? '').toString(),
      avatarColorHex: (map['avatar_color'] ?? '#38BDF8').toString(),
      avatarUrl: (map['avatar_url'] ?? '').toString(),
      goal: (map['goal'] ?? 'both').toString(),
      experienceLevel: (map['experience_level'] ?? 'Intermediate').toString(),
      status: (map['status'] ?? 'Active').toString(),
      isVerified: map['is_verified'] == true || map['is_verified'] == 1,
      isOnline: map['is_online'] == true || map['is_online'] == 1,
      rating: (map['rating'] as num?)?.toDouble() ?? 5.0,
      swapsCount: (map['swaps_count'] as num?)?.toInt() ?? 0,
      skillsCount: rawSkillsCount > 0
          ? rawSkillsCount
          : (offer.length + learn.length),
      skillsOffer: offer,
      skillsLearn: learn,
      bookmarkedSkills: List<String>.from(
        (map['bookmarked_skills'] as List?) ?? const [],
      ),
      blockedUserIds: blocked,
      createdAt: (map['created_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'uid': uid,
    'name': name,
    'email': email,
    'role': role,
    'title': title,
    'bio': bio,
    'location': location,
    'avatar_color': avatarColorHex,
    'avatar_url': avatarUrl,
    'goal': goal,
    'experience_level': experienceLevel,
    'status': status,
    'is_verified': isVerified,
    'is_online': isOnline,
    'rating': rating,
    'swaps_count': swapsCount,
    'skills_offer': skillsOffer,
    'skills_learn': skillsLearn,
    'blocked_users': blockedUserIds,
  };

  AppUser copyWith({
    String? name,
    String? role,
    String? title,
    String? bio,
    String? location,
    String? avatarColorHex,
    String? avatarUrl,
    String? status,
    List<String>? skillsOffer,
    List<String>? skillsLearn,
    List<String>? bookmarkedSkills,
    List<int>? blockedUserIds,
  }) {
    final offer = skillsOffer ?? this.skillsOffer;
    final learn = skillsLearn ?? this.skillsLearn;
    return AppUser(
      id: id,
      uid: uid,
      name: name ?? this.name,
      email: email,
      role: role ?? this.role,
      title: title ?? this.title,
      bio: bio ?? this.bio,
      location: location ?? this.location,
      avatarColorHex: avatarColorHex ?? this.avatarColorHex,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      goal: goal,
      experienceLevel: experienceLevel,
      status: status ?? this.status,
      isVerified: isVerified,
      isOnline: isOnline,
      rating: rating,
      swapsCount: swapsCount,
      skillsCount: offer.length + learn.length,
      skillsOffer: offer,
      skillsLearn: learn,
      bookmarkedSkills: bookmarkedSkills ?? this.bookmarkedSkills,
      blockedUserIds: blockedUserIds ?? this.blockedUserIds,
      createdAt: createdAt,
    );
  }
}
