import 'package:flutter/material.dart';
import 'app_user.dart';

class CategoryModel {
  final int id;
  final String uid;
  final String name;
  final String slug;
  final String description;
  final String iconKey;
  final String colorHex;
  final bool isActive;
  final int sortOrder;
  final int skillsCount;

  const CategoryModel({
    required this.id,
    required this.uid,
    required this.name,
    required this.slug,
    required this.description,
    required this.iconKey,
    required this.colorHex,
    required this.isActive,
    required this.sortOrder,
    required this.skillsCount,
  });

  IconData get icon => DataVisualMapper.iconFromKey(iconKey);
  Color get color => DataVisualMapper.parseHexColor(colorHex);
  String get skillsCountLabel => '$skillsCount ${skillsCount == 1 ? 'Skill' : 'Skills'}';

  factory CategoryModel.fromMap(Map<String, dynamic> map) {
    return CategoryModel(
      id: (map['id'] as num?)?.toInt() ?? 0,
      uid: (map['uid'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      slug: (map['slug'] ?? '').toString(),
      description: (map['description'] ?? '').toString(),
      iconKey: (map['icon_key'] ?? 'category').toString(),
      colorHex: (map['color_hex'] ?? '#7555F6').toString(),
      isActive: map['is_active'] == true || map['is_active'] == 1,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      skillsCount: (map['skills_count'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'uid': uid,
        'name': name,
        'slug': slug,
        'description': description,
        'icon_key': iconKey,
        'color_hex': colorHex,
        'is_active': isActive,
        'sort_order': sortOrder,
      };
}

class SkillModel {
  final int id;
  final String uid;
  final int categoryId;
  final String categoryName;
  final String title;
  final String description;
  final String level;
  final String sessionsFormat;
  final String iconKey;
  final String tagLabel;
  final String tagBgHex;
  final String tagTextHex;
  final int? requestedByUserId;
  final String? requesterName;
  final String approvalStatus;
  final bool isFeatured;
  final bool isBookmarked;
  final String createdAt;

  const SkillModel({
    required this.id,
    required this.uid,
    required this.categoryId,
    required this.categoryName,
    required this.title,
    required this.description,
    required this.level,
    required this.sessionsFormat,
    required this.iconKey,
    required this.tagLabel,
    required this.tagBgHex,
    required this.tagTextHex,
    required this.requestedByUserId,
    required this.requesterName,
    required this.approvalStatus,
    required this.isFeatured,
    required this.isBookmarked,
    required this.createdAt,
  });

  IconData get icon => DataVisualMapper.iconFromKey(iconKey);
  Color get tagBgColor => DataVisualMapper.parseHexColor(tagBgHex, fallback: const Color(0xFFEEF2FF));
  Color get tagTextColor => DataVisualMapper.parseHexColor(tagTextHex, fallback: const Color(0xFF4F46E5));
  String get timeAgo => DataVisualMapper.formatRelativeTime(createdAt);

  factory SkillModel.fromMap(Map<String, dynamic> map) {
    return SkillModel(
      id: (map['id'] as num?)?.toInt() ?? 0,
      uid: (map['uid'] ?? '').toString(),
      categoryId: (map['category_id'] as num?)?.toInt() ?? 0,
      categoryName: (map['category_name'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      description: (map['description'] ?? '').toString(),
      level: (map['level'] ?? 'Intermediate').toString(),
      sessionsFormat: (map['sessions_format'] ?? '3 Sessions • 1 hr each').toString(),
      iconKey: (map['icon_key'] ?? 'star').toString(),
      tagLabel: (map['tag_label'] ?? 'GENERAL').toString(),
      tagBgHex: (map['tag_bg_hex'] ?? '#EEF2FF').toString(),
      tagTextHex: (map['tag_text_hex'] ?? '#4F46E5').toString(),
      requestedByUserId: (map['requested_by_user_id'] as num?)?.toInt(),
      requesterName: (map['requester_name'] ?? map['requested_by_name'])?.toString(),
      approvalStatus: (map['approval_status'] ?? 'Approved').toString(),
      isFeatured: map['is_featured'] == true || map['is_featured'] == 1,
      isBookmarked: map['is_bookmarked'] == true || map['is_bookmarked'] == 1,
      createdAt: (map['created_at'] ?? '').toString(),
    );
  }

  SkillModel copyWith({bool? isBookmarked, String? approvalStatus}) {
    return SkillModel(
      id: id,
      uid: uid,
      categoryId: categoryId,
      categoryName: categoryName,
      title: title,
      description: description,
      level: level,
      sessionsFormat: sessionsFormat,
      iconKey: iconKey,
      tagLabel: tagLabel,
      tagBgHex: tagBgHex,
      tagTextHex: tagTextHex,
      requestedByUserId: requestedByUserId,
      requesterName: requesterName,
      approvalStatus: approvalStatus ?? this.approvalStatus,
      isFeatured: isFeatured,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      createdAt: createdAt,
    );
  }
}
