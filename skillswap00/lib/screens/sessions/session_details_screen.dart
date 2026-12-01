import 'package:flutter/material.dart';
import '../../common/widgets/illustrated_avatar.dart';
import '../../data/data.dart';
import '../mentors/expert_profile_screen.dart';
import 'arrange_session_screen.dart';
import 'meeting_screen.dart';

class SessionDetailsScreen extends StatefulWidget {
  final SessionModel? session;
  final int? sessionId;
  final String title;
  final String status;
  final String dateMonth;
  final String dateDay;
  final String dateYearText;
  final String timeRange;
  final String durationText;
  final String participantName;
  final String participantRole;

  const SessionDetailsScreen({
    super.key,
    this.session,
    this.sessionId,
    this.title = 'UI Design Mentorship &\nPortfolio Review',
    this.status = 'Confirmed',
    this.dateMonth = 'OCT',
    this.dateDay = '24',
    this.dateYearText = 'Thursday, 2024',
    this.timeRange = '14:00 - 15:30',
    this.durationText = '(90 min)',
    this.participantName = 'Marcus Sterling',
    this.participantRole = 'Expert UI/UX Designer',
  });

  @override
  State<SessionDetailsScreen> createState() => _SessionDetailsScreenState();
}

class _SessionDetailsScreenState extends State<SessionDetailsScreen> {
  SessionModel? _liveSession;
  AppUser? _partnerUser;

  @override
  void initState() {
    super.initState();
    _liveSession = widget.session;
    AppState.instance.addListener(_onStateChanged);
    _refreshSession();
  }

  @override
  void dispose() {
    AppState.instance.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) _refreshSession();
  }

  Future<void> _refreshSession() async {
    final id = widget.sessionId ?? widget.session?.id;
    if (id == null || id <= 0) return;
    try {
      final fresh = await AppState.instance.sessions.getSessionDetails(id);
      if (!mounted) return;
      final uid = AppState.instance.currentUserId;
      final partnerId =
          fresh.hostUserId == uid ? fresh.guestUserId : fresh.hostUserId;
      AppUser? partner;
      if (partnerId > 0) {
        try {
          partner = await AppState.instance.users.getUserById(partnerId);
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _liveSession = fresh;
          if (partner != null) _partnerUser = partner;
        });
      }
    } catch (_) {}
  }

  Future<void> _markCompleted() async {
    final s = _liveSession;
    final id = widget.sessionId ?? s?.id;
    if (id == null) return;
    try {
      await AppState.instance.sessions.updateSession(
        id: id,
        status: 'Completed',
      );
      if (s?.swapRequestId != null) {
        await AppState.instance.swaps.updateSwap(
          id: s!.swapRequestId!,
          status: 'Completed',
        );
        await AppState.instance.refreshCurrentUser();
      } else {
        AppState.instance.notifyDataChanged();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Session marked as Completed!'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _liveSession;
    final uid = AppState.instance.currentUserId;
    final title = s?.title ?? widget.title;
    final status = s?.status ?? widget.status;
    final dateMonth = s?.dateMonthShort ?? widget.dateMonth;
    final dateDay = s?.dateDayText ?? widget.dateDay;
    final dateYearText = s?.dateYearText ?? widget.dateYearText;
    final timeRange = s?.timeRange ?? widget.timeRange;
    final durationText = s?.durationText ?? widget.durationText;
    final participantName = _partnerUser?.name ??
        (s != null && uid > 0 ? s.participantNameFor(uid) : widget.participantName);
    final participantRole = _partnerUser?.title ??
        (s != null && uid > 0 ? s.participantRoleFor(uid) : widget.participantRole);
    final partnerId = _partnerUser?.id ??
        (s != null
            ? (s.hostUserId == uid ? s.guestUserId : s.hostUserId)
            : null);

    final isCancelled = status == 'Cancelled';
    final isCompleted = status == 'Completed';
    final badgeBg = isCancelled
        ? const Color(0xFFFEE2E2)
        : isCompleted
            ? const Color(0xFFEEF2FF)
            : const Color(0xFFECFDF5);
    final badgeFg = isCancelled
        ? const Color(0xFFEF4444)
        : isCompleted
            ? const Color(0xFF4F46E5)
            : const Color(0xFF10B981);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Top App Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(
                          color: const Color(0xFFE2E8F0),
                          width: 1.2,
                        ),
                      ),
                      child: const Icon(
                        Icons.chevron_left_rounded,
                        color: Color(0xFF141A28),
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Text(
                    'Session Details',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF141A28),
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ),

            // Scrollable Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),

                    // Status Badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: badgeFg,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            status,
                            style: TextStyle(
                              color: badgeFg,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Session Title (Left-aligned)
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF141A28),
                        height: 1.35,
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Hero Date & Time Gradient Card
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: const LinearGradient(
                          colors: [Color(0xFF6D28D9), Color(0xFF7C3AED)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFF7C3AED,
                            ).withValues(alpha: 0.35),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          // Left Date Box
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  dateMonth,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                Text(
                                  dateDay,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    height: 1.1,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(width: 16),

                          // Middle: Date / Time
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  dateYearText,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  timeRange,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  durationText,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Right: Clock Icon circle
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.access_time_filled_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'SESSION NOTES',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            (s != null && s.notes.trim().isNotEmpty)
                                ? s.notes.trim()
                                : 'No session notes added yet.',
                            style: TextStyle(
                              fontSize: 13,
                              color: (s != null && s.notes.trim().isNotEmpty)
                                  ? const Color(0xFF334155)
                                  : const Color(0xFF94A3B8),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    // Participant Section Header
                    const Text(
                      'PARTICIPANT',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: Color(0xFF94A3B8),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Participant Card
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ExpertProfileScreen(
                              user: _partnerUser,
                              userId: partnerId,
                              name: participantName,
                              role: participantRole,
                              location: _partnerUser?.location ?? '',
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFFE2E8F0),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.02),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Stack(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                      width: 1,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: CustomPaint(
                                      painter: IllustratedAvatarPainter(
                                        accentColor: _partnerUser?.avatarColor ??
                                            const Color(0xFF7555F6),
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Container(
                                    width: 11,
                                    height: 11,
                                    decoration: BoxDecoration(
                                      color: (_partnerUser?.isOnline ?? true)
                                          ? const Color(0xFF10B981)
                                          : const Color(0xFF94A3B8),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(width: 16),

                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    participantName,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF141A28),
                                      height: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    participantRole,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF64748B),
                                      height: 1.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            Container(
                              width: 36,
                              height: 36,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFFF8FAFC),
                              ),
                              child: const Icon(
                                Icons.chevron_right_rounded,
                                color: Color(0xFF94A3B8),
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 32),

                    if (isCompleted) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF2FF),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFE0E7FF)),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.verified_rounded,
                              color: Color(0xFF4F46E5),
                              size: 22,
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'This skill swap session has been marked as Completed.',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF312E81),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      _buildActionButton(
                        context,
                        icon: Icons.event_repeat_rounded,
                        iconColor: const Color(0xFF7555F6),
                        borderColor: const Color(0xFF7555F6),
                        label: 'Schedule Follow-Up Session',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ArrangeSessionScreen(
                                initialPartner: _partnerUser,
                              ),
                            ),
                          );
                        },
                      ),
                    ] else if (!isCancelled) ...[
                      // Meeting button
                      _buildActionButton(
                        context,
                        icon: Icons.videocam_rounded,
                        iconColor: const Color(0xFF7555F6),
                        borderColor: const Color(0xFF7555F6),
                        label: 'Join Jitsi Video Meeting',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => MeetingScreen(
                                session: s,
                                sessionId: widget.sessionId ?? s?.id,
                                title: title,
                                participantName: participantName,
                                participantRole: participantRole,
                                durationText: durationText,
                                timeRange: timeRange,
                              ),
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 14),

                      // Reschedule button
                      _buildActionButton(
                        context,
                        icon: Icons.history_rounded,
                        iconColor: const Color(0xFF64748B),
                        borderColor: const Color(0xFFE2E8F0),
                        label: 'Reschedule',
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ArrangeSessionScreen(
                                existingSession: s,
                                initialPartner: _partnerUser,
                                navigateToDetailsOnSave: false,
                              ),
                            ),
                          );
                          _refreshSession();
                        },
                      ),

                      const SizedBox(height: 14),

                      _buildActionButton(
                        context,
                        icon: Icons.check_circle_outline_rounded,
                        iconColor: const Color(0xFF10B981),
                        borderColor: const Color(0xFFBBF7D0),
                        label: 'Mark Session Completed',
                        onTap: _markCompleted,
                      ),

                      const SizedBox(height: 24),

                      // Cancel Session text button
                      Center(
                        child: GestureDetector(
                          onTap: () => _showCancelDialog(context),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'Cancel Session',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFEF4444),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required Color borderColor,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: 1.5),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: iconColor, size: 20),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF141A28),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCancelDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Cancel Session?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Are you sure you want to cancel this scheduled session? Your mentor will be notified immediately.',
          style: TextStyle(color: Color(0xFF64748B)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Keep Session'),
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
              final id = widget.sessionId ?? _liveSession?.id;
              if (id != null) {
                await AppState.instance.sessions.updateSession(
                  id: id,
                  status: 'Cancelled',
                );
                AppState.instance.notifyDataChanged();
              }
              if (!dialogCtx.mounted || !context.mounted) return;
              Navigator.pop(dialogCtx);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Session cancelled.'),
                  backgroundColor: Color(0xFFEF4444),
                ),
              );
            },
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );
  }
}
