import 'package:flutter/material.dart';
import 'app_user.dart';

class SwapRequestModel {
  final int id;
  final String uid;
  final int senderId;
  final int recipientId;
  final String senderName;
  final String senderTitle;
  final double senderRating;
  final String recipientName;
  final String recipientTitle;
  final double recipientRating;
  final String offeredSkill;
  final String wantedSkill;
  final String personalNote;
  final String status;
  final String createdAt;

  const SwapRequestModel({
    required this.id,
    required this.uid,
    required this.senderId,
    required this.recipientId,
    required this.senderName,
    required this.senderTitle,
    required this.senderRating,
    required this.recipientName,
    required this.recipientTitle,
    required this.recipientRating,
    required this.offeredSkill,
    required this.wantedSkill,
    required this.personalNote,
    required this.status,
    required this.createdAt,
  });

  String get timeLabel => DataVisualMapper.formatRelativeTime(createdAt);

  factory SwapRequestModel.fromMap(Map<String, dynamic> map) {
    return SwapRequestModel(
      id: (map['id'] as num?)?.toInt() ?? 0,
      uid: (map['uid'] ?? '').toString(),
      senderId: (map['sender_id'] as num?)?.toInt() ?? 0,
      recipientId: (map['recipient_id'] as num?)?.toInt() ?? 0,
      senderName: (map['sender_name'] ?? '').toString(),
      senderTitle: (map['sender_title'] ?? '').toString(),
      senderRating: (map['sender_rating'] as num?)?.toDouble() ?? 5.0,
      recipientName: (map['recipient_name'] ?? '').toString(),
      recipientTitle: (map['recipient_title'] ?? '').toString(),
      recipientRating: (map['recipient_rating'] as num?)?.toDouble() ?? 5.0,
      offeredSkill: (map['offered_skill'] ?? '').toString(),
      wantedSkill: (map['wanted_skill'] ?? '').toString(),
      personalNote: (map['personal_note'] ?? '').toString(),
      status: (map['status'] ?? 'Pending').toString(),
      createdAt: (map['created_at'] ?? '').toString(),
    );
  }
}

class SessionMessageModel {
  final int id;
  final int sessionId;
  final int senderUserId;
  final String senderName;
  final String message;
  final String createdAt;

  const SessionMessageModel({
    required this.id,
    required this.sessionId,
    required this.senderUserId,
    required this.senderName,
    required this.message,
    required this.createdAt,
  });

  String get timeLabel => DataVisualMapper.formatRelativeTime(createdAt);

  factory SessionMessageModel.fromMap(Map<String, dynamic> map) {
    return SessionMessageModel(
      id: (map['id'] as num?)?.toInt() ?? 0,
      sessionId: (map['session_id'] as num?)?.toInt() ?? 0,
      senderUserId: (map['sender_user_id'] as num?)?.toInt() ?? 0,
      senderName: (map['sender_name'] ?? '').toString(),
      message: (map['message'] ?? '').toString(),
      createdAt: (map['created_at'] ?? '').toString(),
    );
  }
}

class SessionModel {
  final int id;
  final String uid;
  final int? swapRequestId;
  final int hostUserId;
  final int guestUserId;
  final String hostName;
  final String hostTitle;
  final String guestName;
  final String guestTitle;
  final String title;
  final DateTime sessionDate;
  final String startTime;
  final String timeRange;
  final int durationMinutes;
  final String platform;
  final String status;
  final String highlightColorHex;
  final String notes;
  final List<SessionMessageModel> messages;

  const SessionModel({
    required this.id,
    required this.uid,
    required this.swapRequestId,
    required this.hostUserId,
    required this.guestUserId,
    required this.hostName,
    required this.hostTitle,
    required this.guestName,
    required this.guestTitle,
    required this.title,
    required this.sessionDate,
    required this.startTime,
    required this.timeRange,
    required this.durationMinutes,
    required this.platform,
    required this.status,
    required this.highlightColorHex,
    required this.notes,
    this.messages = const [],
  });

  Color get highlightColor => DataVisualMapper.parseHexColor(highlightColorHex);
  String get durationText => '($durationMinutes min)';
  String get durationLabel => '$durationMinutes min';

  String participantNameFor(int currentUserId) {
    if (currentUserId == hostUserId) return guestName;
    return hostName;
  }

  String participantRoleFor(int currentUserId) {
    if (currentUserId == hostUserId) return guestTitle;
    return hostTitle;
  }

  String get dateMonthShort {
    const months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
    return months[sessionDate.month - 1];
  }

  String get dateDayText => '${sessionDate.day}';

  String get dateYearText {
    const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return '${weekdays[sessionDate.weekday - 1]}, ${sessionDate.year}';
  }

  factory SessionModel.fromMap(Map<String, dynamic> map) {
    final parsedDate = DateTime.tryParse((map['session_date'] ?? '').toString()) ?? DateTime.now();
    final rawMsgs = map['messages'] as List?;
    return SessionModel(
      id: (map['id'] as num?)?.toInt() ?? 0,
      uid: (map['uid'] ?? '').toString(),
      swapRequestId: (map['swap_request_id'] as num?)?.toInt(),
      hostUserId: (map['host_user_id'] as num?)?.toInt() ?? 0,
      guestUserId: (map['guest_user_id'] as num?)?.toInt() ?? 0,
      hostName: (map['host_name'] ?? '').toString(),
      hostTitle: (map['host_title'] ?? '').toString(),
      guestName: (map['guest_name'] ?? '').toString(),
      guestTitle: (map['guest_title'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      sessionDate: DateTime(parsedDate.year, parsedDate.month, parsedDate.day),
      startTime: (map['start_time'] ?? '').toString(),
      timeRange: (map['time_range'] ?? '').toString(),
      durationMinutes: (map['duration_minutes'] as num?)?.toInt() ?? 60,
      platform: (map['platform'] ?? 'Zoom').toString(),
      status: (map['status'] ?? 'Confirmed').toString(),
      highlightColorHex: (map['highlight_color_hex'] ?? '#7555F6').toString(),
      notes: (map['notes'] ?? '').toString(),
      messages: rawMsgs == null
          ? const []
          : rawMsgs.map((e) => SessionMessageModel.fromMap(Map<String, dynamic>.from(e as Map))).toList(),
    );
  }
}
