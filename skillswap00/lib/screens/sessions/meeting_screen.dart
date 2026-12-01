import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../common/widgets/illustrated_avatar.dart';
import '../../data/data.dart';

/// Interactive Jitsi Meet + Firebase RTDB Video Call Screen
class MeetingScreen extends StatefulWidget {
  final SessionModel? session;
  final int? sessionId;
  final String title;
  final String participantName;
  final String participantRole;
  final String durationText;
  final String timeRange;

  const MeetingScreen({
    super.key,
    this.session,
    this.sessionId,
    this.title = 'SkillSwap Video Session',
    this.participantName = 'Session Partner',
    this.participantRole = 'SkillSwap Mentor',
    this.durationText = '(60 min)',
    this.timeRange = 'Scheduled Session',
  });

  @override
  State<MeetingScreen> createState() => _MeetingScreenState();
}

class _MeetingScreenState extends State<MeetingScreen> {
  SessionModel? _liveSession;
  StreamSubscription<SessionModel>? _sessionSub;
  StreamSubscription<List<SessionMessageModel>>? _messagesSub;

  int _elapsedSeconds = 0;
  Timer? _callTimer;

  // In-call state synced with Jitsi & Firebase RTDB
  bool _isMuted = false;
  bool _isVideoOn = true;
  bool _isSpeakerOn = true;
  bool _isScreenSharing = false;
  bool _isTileExpanded = false;
  bool _isJoiningJitsi = false;
  bool _isInJitsiCall = false;

  String _meetingRoom = '';
  String _meetingUrl = '';
  String _sessionNotes = '';
  List<SessionMessageModel> _messages = [];

  int? get _effectiveSessionId =>
      widget.sessionId ?? widget.session?.id ?? _liveSession?.id;

  @override
  void initState() {
    super.initState();
    _liveSession = widget.session;
    _sessionNotes = widget.session?.notes ?? '';
    _meetingRoom = widget.session?.effectiveMeetingRoom ?? _fallbackRoomName();
    _meetingUrl =
        widget.session?.effectiveMeetingUrl ??
        'https://meet.jit.si/$_meetingRoom';
    _syncElapsedFromSession(widget.session);
    _initFirebaseSession();
  }

  String _fallbackRoomName() {
    final id = widget.sessionId ?? widget.session?.id;
    if (id != null && id > 0) return 'skillswap-session-$id';
    final slug = widget.title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    return 'skillswap-${slug.isEmpty ? 'meeting' : slug}';
  }

  Future<void> _initFirebaseSession() async {
    final sid = _effectiveSessionId;
    if (sid == null || sid <= 0) return;

    try {
      final room = await AppState.instance.sessions.ensureMeetingRoom(sid);
      final detail = await AppState.instance.sessions.getSessionDetails(sid);
      if (mounted) {
        setState(() {
          _liveSession = detail;
          _meetingRoom = room;
          _meetingUrl = 'https://meet.jit.si/$room';
          _sessionNotes = detail.notes;
          _messages = detail.messages;
        });
        _syncElapsedFromSession(detail);
      }

      _sessionSub = AppState.instance.sessions.watchSession(sid).listen((s) {
        if (!mounted) return;
        setState(() {
          _liveSession = s;
          if (s.effectiveMeetingRoom.isNotEmpty) {
            _meetingRoom = s.effectiveMeetingRoom;
            _meetingUrl = s.effectiveMeetingUrl;
          }
          _sessionNotes = s.notes;
        });
        _syncElapsedFromSession(s);
      });

      _messagesSub = AppState.instance.sessions
          .watchSessionMessages(sid)
          .listen((msgs) {
            if (!mounted) return;
            setState(() {
              _messages = msgs;
            });
          });
    } catch (_) {}
  }

  void _syncElapsedFromSession(SessionModel? s) {
    if (s != null && s.isCallLive && s.callStartedAt.isNotEmpty) {
      final started = DateTime.tryParse(s.callStartedAt);
      if (started != null) {
        final diff = DateTime.now().difference(started).inSeconds;
        _elapsedSeconds = diff > 0 ? diff : 0;
      }
      _ensureTimerRunning();
    } else if (_isInJitsiCall) {
      _ensureTimerRunning();
    } else if (!(s?.isCallLive ?? false)) {
      _callTimer?.cancel();
      _callTimer = null;
    }
  }

  void _ensureTimerRunning() {
    if (_callTimer != null && _callTimer!.isActive) return;
    _callTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _elapsedSeconds++;
        });
      }
    });
  }

  @override
  void dispose() {
    _callTimer?.cancel();
    _sessionSub?.cancel();
    _messagesSub?.cancel();
    super.dispose();
  }

  String _formatCallDuration(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  Future<void> _joinJitsiCall() async {
    if (_isJoiningJitsi) return;
    setState(() => _isJoiningJitsi = true);

    final user = AppState.instance.currentUser;
    final displayName = (user != null && user.name.trim().isNotEmpty)
        ? user.name.trim()
        : 'SkillSwap Member';
    final sid = _effectiveSessionId;
    final title = _liveSession?.title ?? widget.title;

    try {
      final launchedNative = await JitsiMeetingService.instance
          .joinSessionMeeting(
            sessionId: sid,
            roomName: _meetingRoom,
            subject: title,
            displayName: displayName,
            email: user?.email,
            avatarUrl: user?.avatarUrl,
            startAudioMuted: _isMuted,
            startVideoMuted: !_isVideoOn,
            onConferenceJoined: () {
              if (!mounted) return;
              setState(() => _isInJitsiCall = true);
              _ensureTimerRunning();
            },
            onConferenceTerminated: () {
              if (!mounted) return;
              setState(() => _isInJitsiCall = false);
              _callTimer?.cancel();
              _callTimer = null;
            },
            onAudioMutedChanged: (muted) {
              if (mounted) setState(() => _isMuted = muted);
            },
            onVideoMutedChanged: (muted) {
              if (mounted) setState(() => _isVideoOn = !muted);
            },
          );

      if (!mounted) return;
      setState(() {
        _isInJitsiCall = true;
      });
      _ensureTimerRunning();

      if (!launchedNative) {
        await Clipboard.setData(ClipboardData(text: _meetingUrl));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Jitsi native video runs on Android/iOS. Firebase synced & meeting link copied: $_meetingUrl',
            ),
            backgroundColor: const Color(0xFF7555F6),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not start Jitsi call: $e'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isJoiningJitsi = false);
    }
  }

  Future<void> _toggleMute() async {
    final nextMuted = !_isMuted;
    setState(() => _isMuted = nextMuted);
    await JitsiMeetingService.instance.setAudioMuted(nextMuted);
    final sid = _effectiveSessionId;
    final uid = AppState.instance.currentUserId;
    if (sid != null && sid > 0 && uid > 0) {
      await AppState.instance.sessions.updateMeetingState(
        sessionId: sid,
        userId: uid,
        isMuted: nextMuted,
      );
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(nextMuted ? 'Microphone muted' : 'Microphone unmuted'),
        duration: const Duration(seconds: 1),
        backgroundColor: const Color(0xFF1F293D),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _toggleVideo() async {
    final nextVideoOn = !_isVideoOn;
    setState(() => _isVideoOn = nextVideoOn);
    await JitsiMeetingService.instance.setVideoMuted(!nextVideoOn);
    final sid = _effectiveSessionId;
    final uid = AppState.instance.currentUserId;
    if (sid != null && sid > 0 && uid > 0) {
      await AppState.instance.sessions.updateMeetingState(
        sessionId: sid,
        userId: uid,
        isVideoOn: nextVideoOn,
      );
    }
  }

  Future<void> _leaveCall() async {
    await JitsiMeetingService.instance.hangUp();
    final sid = _effectiveSessionId;
    final uid = AppState.instance.currentUserId;
    if (sid != null && sid > 0) {
      try {
        await AppState.instance.sessions.updateMeetingState(
          sessionId: sid,
          callStatus: 'Ended',
          userId: uid > 0 ? uid : null,
          isJoined: false,
        );
      } catch (_) {}
    }
    _callTimer?.cancel();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = _liveSession;
    final uid = AppState.instance.currentUserId;
    final title = s?.title ?? widget.title;
    final participantName = (s != null && uid > 0)
        ? s.participantNameFor(uid)
        : widget.participantName;
    final participantRole = (s != null && uid > 0)
        ? s.participantRoleFor(uid)
        : widget.participantRole;
    final durationText = s?.durationText ?? widget.durationText;
    final timeRange = s?.timeRange ?? widget.timeRange;
    final isLive = _isInJitsiCall || (s?.isCallLive ?? false);
    final callStatusLabel = isLive
        ? 'Live • ${_formatCallDuration(_elapsedSeconds)}'
        : (s?.callStatus == 'Ended'
              ? 'Call Ended • Ready to Rejoin'
              : 'Ready • Jitsi Meet');

    final activeCount =
        s?.activeParticipants.values.where((p) => p['joined'] == true).length ??
        0;

    return Scaffold(
      backgroundColor: const Color(0xFF0E131F),
      body: SafeArea(
        child: Stack(
          children: [
            // Main Video Canvas
            Positioned.fill(
              child: GestureDetector(
                onTap: () {
                  if (_isTileExpanded) {
                    setState(() => _isTileExpanded = false);
                  }
                },
                child: Container(
                  color: const Color(0xFF0E131F),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 60),
                      // Jitsi Meet Room Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: const Color(0xFF161E2E),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: isLive
                                ? const Color(0xFF10B981).withValues(alpha: 0.5)
                                : const Color(0xFF28364C),
                            width: 1.4,
                          ),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: isLive
                                    ? const Color(
                                        0xFF10B981,
                                      ).withValues(alpha: 0.16)
                                    : const Color(
                                        0xFF7555F6,
                                      ).withValues(alpha: 0.18),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.videocam_rounded,
                                color: isLive
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFF9F85FF),
                                size: 32,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              isLive
                                  ? 'Jitsi Video Room Active'
                                  : 'Join Jitsi Video Call',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Room: $_meetingRoom',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (activeCount > 0) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF10B981,
                                  ).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '$activeCount participant${activeCount == 1 ? '' : 's'} connected in Firebase',
                                  style: const TextStyle(
                                    color: Color(0xFF10B981),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 18),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: ElevatedButton.icon(
                                onPressed: _isJoiningJitsi
                                    ? null
                                    : _joinJitsiCall,
                                icon: _isJoiningJitsi
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.video_call_rounded,
                                        size: 22,
                                      ),
                                label: Text(
                                  _isJoiningJitsi
                                      ? 'Connecting...'
                                      : (isLive
                                            ? 'Open Jitsi Call View'
                                            : 'Start / Join Video Call'),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF7555F6),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            GestureDetector(
                              onTap: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: _meetingUrl),
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Copied Jitsi room link: $_meetingUrl',
                                    ),
                                    backgroundColor: const Color(0xFF1F293D),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              },
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.link_rounded,
                                    color: Color(0xFF94A3B8),
                                    size: 15,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      _meetingUrl,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFF94A3B8),
                                        fontSize: 11.5,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Top App Bar: Back button, Session Title & Live Timer
            Positioned(
              top: 16,
              left: 20,
              right: 20,
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => _confirmExitCall(context),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF222B3D),
                        border: Border.all(
                          color: const Color(0xFF334155).withValues(alpha: 0.5),
                          width: 1.2,
                        ),
                      ),
                      child: const Icon(
                        Icons.chevron_left_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: isLive
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFF94A3B8),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              callStatusLabel,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFCBD5E1),
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Compact Self-Preview Tile (Top-Right)
            Positioned(
              top: 84,
              right: 20,
              child: GestureDetector(
                onTap: () => setState(() => _isTileExpanded = !_isTileExpanded),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeInOut,
                  width: _isTileExpanded
                      ? MediaQuery.of(context).size.width - 40
                      : 108,
                  height: _isTileExpanded ? 220 : 136,
                  decoration: BoxDecoration(
                    color: const Color(0xFF212B3B),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF334155).withValues(alpha: 0.8),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (_isVideoOn)
                        Positioned(
                          bottom: -10,
                          child: SizedBox(
                            width: _isTileExpanded ? 170 : 100,
                            height: _isTileExpanded ? 200 : 130,
                            child: const CustomPaint(
                              painter: IllustratedAvatarPainter(),
                            ),
                          ),
                        )
                      else
                        const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.videocam_off_rounded,
                                color: Color(0xFF94A3B8),
                                size: 28,
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Camera Off',
                                style: TextStyle(
                                  color: Color(0xFF94A3B8),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _isTileExpanded
                                ? Icons.fullscreen_exit_rounded
                                : Icons.fullscreen_rounded,
                            color: Colors.white.withValues(alpha: 0.85),
                            size: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Floating Participant Badge (Bottom-Left above control dock)
            Positioned(
              left: 24,
              bottom: 114,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF141C2B).withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFF263348),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFF2A364C),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: const CustomPaint(
                              painter: IllustratedAvatarPainter(),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: isLive
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFF94A3B8),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFF141C2B),
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          participantName,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          participantRole,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Bottom Control Bar Dock
            Positioned(
              left: 20,
              right: 20,
              bottom: 24,
              child: Container(
                height: 74,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF161E2E),
                  borderRadius: BorderRadius.circular(37),
                  border: Border.all(
                    color: const Color(0xFF28364C),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildDockButton(
                      icon: _isMuted
                          ? Icons.mic_off_rounded
                          : Icons.mic_rounded,
                      backgroundColor: _isMuted
                          ? const Color(0xFFEF4444)
                          : const Color(0xFF263246),
                      iconColor: Colors.white,
                      onTap: _toggleMute,
                    ),
                    _buildDockButton(
                      icon: Icons.access_time_filled_rounded,
                      backgroundColor: const Color(0xFF7555F6),
                      iconColor: Colors.white,
                      onTap: () => _showSessionInfoSheet(
                        context,
                        title: title,
                        participantName: participantName,
                        participantRole: participantRole,
                        timeRange: timeRange,
                        durationText: durationText,
                        isLive: isLive,
                      ),
                    ),
                    _buildDockButton(
                      icon: Icons.calendar_month_rounded,
                      backgroundColor: const Color(0xFF263246),
                      iconColor: Colors.white,
                      onTap: () => _showAgendaSheet(context),
                    ),
                    _buildDockButton(
                      icon: Icons.more_horiz_rounded,
                      backgroundColor: const Color(0xFF263246),
                      iconColor: Colors.white,
                      onTap: () => _showMoreOptionsSheet(context),
                    ),
                    _buildDockButton(
                      icon: Icons.call_end_rounded,
                      backgroundColor: const Color(0xFFF43F5E),
                      iconColor: Colors.white,
                      onTap: () => _confirmExitCall(context),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDockButton({
    required IconData icon,
    required Color backgroundColor,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: backgroundColor,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: iconColor, size: 22),
      ),
    );
  }

  void _showSessionInfoSheet(
    BuildContext context, {
    required String title,
    required String participantName,
    required String participantRole,
    required String timeRange,
    required String durationText,
    required bool isLive,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141C2B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF334155),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color:
                        (isLive
                                ? const Color(0xFF10B981)
                                : const Color(0xFF7555F6))
                            .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.circle,
                        color: isLive
                            ? const Color(0xFF10B981)
                            : const Color(0xFF7555F6),
                        size: 8,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isLive ? 'Live on Jitsi' : 'Jitsi Meet Ready',
                        style: TextStyle(
                          color: isLive
                              ? const Color(0xFF10B981)
                              : const Color(0xFF9F85FF),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Text(
                  _formatCallDuration(_elapsedSeconds),
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF1E283A),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF2A374E)),
              ),
              child: Column(
                children: [
                  _buildInfoRow('Participant', participantName),
                  const Divider(color: Color(0xFF2A374E), height: 18),
                  _buildInfoRow('Role', participantRole),
                  const Divider(color: Color(0xFF2A374E), height: 18),
                  _buildInfoRow('Scheduled Time', timeRange),
                  const Divider(color: Color(0xFF2A374E), height: 18),
                  _buildInfoRow('Duration', durationText),
                  const Divider(color: Color(0xFF2A374E), height: 18),
                  _buildInfoRow('Jitsi Room', _meetingRoom),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF94A3B8),
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  void _showAgendaSheet(BuildContext context) {
    final noteController = TextEditingController(text: _sessionNotes);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141C2B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          20,
          24,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF334155),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Session Notes (Firebase Synced)',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _sessionNotes.isNotEmpty
                  ? _sessionNotes
                  : 'No shared notes saved yet for this session.',
              style: const TextStyle(
                color: Color(0xFFCBD5E1),
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF1E283A),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF2A374E)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.edit_note_rounded, color: Color(0xFF94A3B8)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: noteController,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: const InputDecoration(
                        hintText: 'Add or update meeting note...',
                        hintStyle: TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 13,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () async {
                      final newNote = noteController.text.trim();
                      setState(() => _sessionNotes = newNote);
                      final sid = _effectiveSessionId;
                      if (sid != null && sid > 0) {
                        await AppState.instance.sessions.updateSession(
                          id: sid,
                          notes: newNote,
                        );
                        AppState.instance.notifyDataChanged();
                      }
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Meeting note saved to Firebase!'),
                          backgroundColor: Color(0xFF10B981),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: Color(0xFF7555F6),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_upward_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMoreOptionsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141C2B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF334155),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              _buildOptionTile(
                icon: _isVideoOn
                    ? Icons.videocam_rounded
                    : Icons.videocam_off_rounded,
                title: _isVideoOn ? 'Turn Off Video' : 'Turn On Video',
                iconColor: _isVideoOn
                    ? const Color(0xFF7555F6)
                    : const Color(0xFFEF4444),
                onTap: () async {
                  await _toggleVideo();
                  setModalState(() {});
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
              _buildOptionTile(
                icon: _isSpeakerOn
                    ? Icons.volume_up_rounded
                    : Icons.volume_mute_rounded,
                title: _isSpeakerOn
                    ? 'Switch to Earpiece'
                    : 'Switch to Speaker',
                iconColor: const Color(0xFFF59E0B),
                onTap: () {
                  setState(() => _isSpeakerOn = !_isSpeakerOn);
                  setModalState(() {});
                  Navigator.pop(ctx);
                },
              ),
              _buildOptionTile(
                icon: Icons.chat_bubble_outline_rounded,
                title: 'In-Call Messages (Firebase)',
                iconColor: const Color(0xFF10B981),
                onTap: () {
                  Navigator.pop(ctx);
                  _showChatSheet(context);
                },
              ),
              _buildOptionTile(
                icon: Icons.screen_share_rounded,
                title: _isScreenSharing ? 'Stop Screen Share' : 'Share Screen',
                iconColor: const Color(0xFFA855F7),
                onTap: () async {
                  final next = !_isScreenSharing;
                  setState(() => _isScreenSharing = next);
                  await JitsiMeetingService.instance.toggleScreenShare(next);
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        next
                            ? 'Screen sharing enabled in Jitsi'
                            : 'Screen sharing stopped',
                      ),
                      backgroundColor: const Color(0xFF7555F6),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOptionTile({
    required IconData icon,
    required String title,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: Color(0xFF64748B),
        size: 20,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onTap: onTap,
    );
  }

  void _showChatSheet(BuildContext context) {
    final textController = TextEditingController();
    final uid = AppState.instance.currentUserId;
    final sid = _effectiveSessionId;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141C2B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: SizedBox(
          height: 380,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFF334155),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'In-Call Messages',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: sid != null && sid > 0
                    ? StreamBuilder<List<SessionMessageModel>>(
                        stream: AppState.instance.sessions.watchSessionMessages(
                          sid,
                        ),
                        initialData: _messages,
                        builder: (ctx, snap) {
                          final list = snap.data ?? _messages;
                          if (list.isEmpty) {
                            return const Center(
                              child: Text(
                                'No messages yet. Say hello!',
                                style: TextStyle(
                                  color: Color(0xFF64748B),
                                  fontSize: 13,
                                ),
                              ),
                            );
                          }
                          return ListView.builder(
                            itemCount: list.length,
                            itemBuilder: (ctx, i) {
                              final msg = list[i];
                              final isMe = msg.senderUserId == uid;
                              return Align(
                                alignment: isMe
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isMe
                                        ? const Color(0xFF7555F6)
                                        : const Color(0xFF1E283A),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: isMe
                                        ? CrossAxisAlignment.end
                                        : CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isMe ? 'You' : msg.senderName,
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.7,
                                          ),
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        msg.message,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        msg.timeLabel,
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.6,
                                          ),
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      )
                    : const Center(
                        child: Text(
                          'Messages are synced when a session is selected.',
                          style: TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 13,
                          ),
                        ),
                      ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E283A),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF2A374E)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: textController,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Type a message...',
                          hintStyle: TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 13,
                          ),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () async {
                        final msgText = textController.text.trim();
                        if (msgText.isEmpty ||
                            sid == null ||
                            sid <= 0 ||
                            uid <= 0)
                          return;
                        textController.clear();
                        await AppState.instance.sessions.sendSessionMessage(
                          sessionId: sid,
                          senderUserId: uid,
                          message: msgText,
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: Color(0xFF7555F6),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.send_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmExitCall(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFF161E2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Leave Meeting?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Are you sure you want to leave this session? You can rejoin anytime before it concludes.',
          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text(
              'Stay in Call',
              style: TextStyle(
                color: Color(0xFFCBD5E1),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () async {
              Navigator.pop(dialogCtx);
              await _leaveCall();
            },
            child: const Text(
              'Leave Call',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Convenience alias if referenced as UpcomingMeetingScreen
typedef UpcomingMeetingScreen = MeetingScreen;
