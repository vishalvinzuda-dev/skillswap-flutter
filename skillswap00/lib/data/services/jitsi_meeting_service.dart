import 'package:flutter/foundation.dart';
import 'package:jitsi_meet_flutter_sdk/jitsi_meet_flutter_sdk.dart';
import '../app_state.dart';

/// Coordinates Jitsi Meet video calls and syncs live call/participant state with Firebase RTDB.
class JitsiMeetingService {
  JitsiMeetingService._();

  static final JitsiMeetingService instance = JitsiMeetingService._();

  final JitsiMeet _jitsiMeet = JitsiMeet();

  bool get isNativeSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Joins the Jitsi conference room for [sessionId] and syncs state to Firebase RTDB.
  /// Returns `true` if the native Jitsi Meet SDK launched, or `false` on unsupported
  /// platforms (such as Web or Desktop).
  Future<bool> joinSessionMeeting({
    required int? sessionId,
    required String roomName,
    required String subject,
    required String displayName,
    String? email,
    String? avatarUrl,
    bool startAudioMuted = false,
    bool startVideoMuted = false,
    VoidCallback? onConferenceJoined,
    VoidCallback? onConferenceTerminated,
    ValueChanged<bool>? onAudioMutedChanged,
    ValueChanged<bool>? onVideoMutedChanged,
    ValueChanged<String>? onParticipantJoined,
    ValueChanged<String>? onParticipantLeft,
    void Function(String senderId, String message)? onChatMessageReceived,
  }) async {
    final uid = AppState.instance.currentUserId;
    final cleanRoom = roomName.trim().isNotEmpty
        ? roomName.trim()
        : 'skillswap-session-${sessionId ?? DateTime.now().millisecondsSinceEpoch}';

    if (sessionId != null && sessionId > 0) {
      await AppState.instance.sessions.ensureMeetingRoom(sessionId);
      await AppState.instance.sessions.updateMeetingState(
        sessionId: sessionId,
        callStatus: 'Live',
        userId: uid > 0 ? uid : null,
        userName: displayName,
        isJoined: true,
        isMuted: startAudioMuted,
        isVideoOn: !startVideoMuted,
      );
    }

    if (!isNativeSupported) {
      onConferenceJoined?.call();
      return false;
    }

    final options = JitsiMeetConferenceOptions(
      serverURL: 'https://meet.jit.si',
      room: cleanRoom,
      configOverrides: {
        'startWithAudioMuted': startAudioMuted,
        'startWithVideoMuted': startVideoMuted,
        'subject': subject,
        'prejoinPageEnabled': false,
      },
      featureFlags: {
        FeatureFlags.welcomePageEnabled: false,
        FeatureFlags.unsafeRoomWarningEnabled: false,
        FeatureFlags.preJoinPageEnabled: false,
        FeatureFlags.callIntegrationEnabled: false,
      },
      userInfo: JitsiMeetUserInfo(
        displayName: displayName,
        email: (email != null && email.trim().isNotEmpty) ? email.trim() : null,
        avatar: (avatarUrl != null && avatarUrl.trim().isNotEmpty)
            ? avatarUrl.trim()
            : null,
      ),
    );

    final listener = JitsiMeetEventListener(
      conferenceWillJoin: (_) {},
      conferenceJoined: (_) {
        if (sessionId != null && sessionId > 0) {
          AppState.instance.sessions
              .updateMeetingState(
                sessionId: sessionId,
                callStatus: 'Live',
                userId: uid > 0 ? uid : null,
                userName: displayName,
                isJoined: true,
              )
              .catchError((_) {});
        }
        onConferenceJoined?.call();
      },
      conferenceTerminated: (_, _) {
        if (sessionId != null && sessionId > 0) {
          AppState.instance.sessions
              .updateMeetingState(
                sessionId: sessionId,
                callStatus: 'Ended',
                userId: uid > 0 ? uid : null,
                userName: displayName,
                isJoined: false,
              )
              .catchError((_) {});
        }
        onConferenceTerminated?.call();
      },
      readyToClose: () {
        if (sessionId != null && sessionId > 0) {
          AppState.instance.sessions
              .updateMeetingState(
                sessionId: sessionId,
                userId: uid > 0 ? uid : null,
                userName: displayName,
                isJoined: false,
              )
              .catchError((_) {});
        }
        onConferenceTerminated?.call();
      },
      audioMutedChanged: (muted) {
        if (sessionId != null && sessionId > 0 && uid > 0) {
          AppState.instance.sessions
              .updateMeetingState(
                sessionId: sessionId,
                userId: uid,
                isMuted: muted,
              )
              .catchError((_) {});
        }
        onAudioMutedChanged?.call(muted);
      },
      videoMutedChanged: (muted) {
        if (sessionId != null && sessionId > 0 && uid > 0) {
          AppState.instance.sessions
              .updateMeetingState(
                sessionId: sessionId,
                userId: uid,
                isVideoOn: !muted,
              )
              .catchError((_) {});
        }
        onVideoMutedChanged?.call(muted);
      },
      participantJoined: (_, name, _, participantId) {
        final label = (name != null && name.trim().isNotEmpty)
            ? name.trim()
            : (participantId ?? 'Participant');
        onParticipantJoined?.call(label);
      },
      participantLeft: (participantId) {
        if (participantId != null) {
          onParticipantLeft?.call(participantId);
        }
      },
      chatMessageReceived: (senderId, message, _, _) {
        onChatMessageReceived?.call(senderId, message);
      },
    );

    await _jitsiMeet.join(options, listener);
    return true;
  }

  Future<void> setAudioMuted(bool muted) async {
    if (!isNativeSupported) return;
    try {
      await _jitsiMeet.setAudioMuted(muted);
    } catch (_) {}
  }

  Future<void> setVideoMuted(bool muted) async {
    if (!isNativeSupported) return;
    try {
      await _jitsiMeet.setVideoMuted(muted);
    } catch (_) {}
  }

  Future<void> toggleScreenShare(bool enabled) async {
    if (!isNativeSupported) return;
    try {
      await _jitsiMeet.toggleScreenShare(enabled);
    } catch (_) {}
  }

  Future<void> openChat() async {
    if (!isNativeSupported) return;
    try {
      await _jitsiMeet.openChat();
    } catch (_) {}
  }

  Future<void> hangUp() async {
    if (!isNativeSupported) return;
    try {
      await _jitsiMeet.hangUp();
    } catch (_) {}
  }
}
