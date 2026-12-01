import 'package:flutter/material.dart';
import '../../../common/widgets/illustrated_avatar.dart';
import '../../../data/data.dart';
import '../../mentors/expert_profile_screen.dart';
import '../../mentors/find_mentor_screen.dart';
import '../../mentors/ui_designers_screen.dart';
import '../../sessions/meeting_screen.dart';
import '../../sessions/schedule_screen.dart';
import '../../sessions/session_details_screen.dart';
import '../../skills/design_skills_screen.dart';
import '../../skills/top_categories_screen.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  bool _isLoading = true;
  List<CategoryModel> _categories = [];
  List<SkillModel> _featuredSkills = [];
  List<AppUser> _topMentors = [];
  List<SessionModel> _upcomingSessions = [];
  int _selectedCategoryIdx = 0;

  @override
  void initState() {
    super.initState();
    AppState.instance.addListener(_onAppStateChanged);
    _loadData();
  }

  @override
  void dispose() {
    AppState.instance.removeListener(_onAppStateChanged);
    super.dispose();
  }

  void _onAppStateChanged() {
    if (mounted) _loadData();
  }

  Future<void> _loadData() async {
    final state = AppState.instance;
    final uid = state.currentUserId;
    try {
      final results = await Future.wait([
        state.categories.getCategories(activeOnly: true),
        state.skills.getSkills(
          userId: uid > 0 ? uid : null,
          approvalStatus: 'Approved',
          featuredOnly: true,
        ),
        state.users.getUsers(
          mentorsOnly: true,
          excludeUserId: uid > 0 ? uid : null,
        ),
        if (uid > 0)
          state.sessions.getSessions(userId: uid)
        else
          Future.value(<SessionModel>[]),
      ]);

      if (!mounted) return;
      final cats = results[0] as List<CategoryModel>;
      final featured = results[1] as List<SkillModel>;
      final mentors = results[2] as List<AppUser>;
      final sessions = (results[3] as List<SessionModel>)
          .where((s) => s.status != 'Cancelled' && s.status != 'Completed')
          .toList();

      setState(() {
        _categories = cats.take(4).toList();
        _featuredSkills = featured;
        _topMentors = mentors.take(4).toList();
        _upcomingSessions = sessions.take(3).toList();
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _greetingText() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning,';
    if (hour < 17) return 'Good afternoon,';
    return 'Good evening,';
  }

  @override
  Widget build(BuildContext context) {
    final user = AppState.instance.currentUser;
    final firstName = (user?.name ?? 'Explorer').split(' ').first;
    final featured = _featuredSkills.isNotEmpty ? _featuredSkills.first : null;
    final featuredMentor = _topMentors.isNotEmpty ? _topMentors.first : null;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Header
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _greetingText(),
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Hello $firstName!',
                      style: const TextStyle(
                        color: Color(0xFF141A28),
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ],
                ),
              ),

              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                // Categories Section
                _buildSectionHeader(
                  title: 'Categories',
                  action: 'See All',
                  onActionTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TopCategoriesScreen(),
                      ),
                    );
                  },
                ),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(_categories.length, (index) {
                      final cat = _categories[index];
                      return _buildCategoryButton(
                        context: context,
                        icon: cat.icon,
                        label: cat.name,
                        isSelected: _selectedCategoryIdx == index,
                        onTap: () {
                          setState(() => _selectedCategoryIdx = index);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DesignSkillsScreen(
                                categoryId: cat.id,
                                categoryTitle: '${cat.name} Skills',
                              ),
                            ),
                          );
                        },
                      );
                    }),
                  ),
                ),

                const SizedBox(height: 28),

                // Featured Skills Section
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    'Featured Skills',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF141A28),
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => UIDesignersScreen(
                            skillCategory: featured?.title ?? 'UI Designers',
                          ),
                        ),
                      );
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Center(
                            child: _FeaturedDesignIllustration(),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            featured?.title ?? 'UI/UX Design Masterclass',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF141A28),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              GestureDetector(
                                onTap: () {
                                  final targetUserId = featured?.requestedByUserId ?? featuredMentor?.id;
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ExpertProfileScreen(
                                        user: targetUserId == featuredMentor?.id ? featuredMentor : null,
                                        userId: targetUserId,
                                        name: featured?.requesterName ??
                                            featuredMentor?.name ??
                                            'Sarah Jenkins',
                                        role: featuredMentor?.title ?? 'Senior UI Designer',
                                      ),
                                    ),
                                  );
                                },
                                child: Row(
                                  children: [
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: featuredMentor?.avatarColor ??
                                            const Color(0xFF3B82F6),
                                      ),
                                      child: const Icon(
                                        Icons.person_rounded,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      featured?.requesterName ??
                                          featuredMentor?.name ??
                                          'Sarah Jenkins',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF64748B),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.all(5),
                                decoration: const BoxDecoration(
                                  color: Color(0xFFEEF2FF),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.person_add_alt_1_rounded,
                                  size: 14,
                                  color: Color(0xFF7555F6),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // Top Mentors Section
                _buildSectionHeader(
                  title: 'Top Mentors',
                  action: 'View All',
                  onActionTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const FindMentorScreen(),
                      ),
                    );
                  },
                ),

                if (_topMentors.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      'No mentors available yet.',
                      style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: _topMentors.take(3).map((mentor) {
                        return _buildMentorItem(
                          context: context,
                          mentor: mentor,
                        );
                      }).toList(),
                    ),
                  ),

                const SizedBox(height: 28),

                // Upcoming Sessions Section
                _buildSectionHeader(
                  title: 'Upcoming Sessions',
                  action: 'My Schedule',
                  onActionTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ScheduleScreen(showBackButton: true),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 6),

                if (_upcomingSessions.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.event_available_rounded, color: Color(0xFF7555F6)),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'No upcoming sessions scheduled yet. Find a mentor to book a swap!',
                              style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...List.generate(_upcomingSessions.length, (i) {
                    final s = _upcomingSessions[i];
                    final uid = AppState.instance.currentUserId;
                    final partnerName = s.participantNameFor(uid);
                    final partnerRole = s.participantRoleFor(uid);
                    final hasJoin = i == 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildUpcomingSessionCard(
                        context: context,
                        month: s.dateMonthShort,
                        day: s.dateDayText,
                        title: s.title,
                        time: s.timeRange,
                        hasJoinButton: hasJoin,
                        onCardTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SessionDetailsScreen(
                                session: s,
                                sessionId: s.id,
                                title: s.title,
                                status: s.status,
                                dateMonth: s.dateMonthShort,
                                dateDay: s.dateDayText,
                                dateYearText: s.dateYearText,
                                timeRange: s.timeRange,
                                durationText: s.durationText,
                                participantName: partnerName,
                                participantRole: partnerRole,
                              ),
                            ),
                          );
                        },
                        onActionTap: () {
                          if (hasJoin) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MeetingScreen(
                                  session: s,
                                  sessionId: s.id,
                                  title: s.title,
                                  participantName: partnerName,
                                  participantRole: partnerRole,
                                  durationText: s.durationText,
                                  timeRange: s.timeRange,
                                ),
                              ),
                            );
                          } else {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SessionDetailsScreen(
                                  session: s,
                                  sessionId: s.id,
                                  title: s.title,
                                  status: s.status,
                                  dateMonth: s.dateMonthShort,
                                  dateDay: s.dateDayText,
                                  dateYearText: s.dateYearText,
                                  timeRange: s.timeRange,
                                  durationText: s.durationText,
                                  participantName: partnerName,
                                  participantRole: partnerRole,
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    );
                  }),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required String action,
    VoidCallback? onActionTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Color(0xFF141A28),
            ),
          ),
          GestureDetector(
            onTap: onActionTap,
            child: Text(
              action,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF7B61FF),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFFEEF2FF) : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isSelected ? Colors.transparent : const Color(0xFFE2E8F0),
                width: 1.2,
              ),
            ),
            child: Icon(
              icon,
              color: const Color(0xFF141A28),
              size: 26,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF475569),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMentorItem({
    required BuildContext context,
    required AppUser mentor,
  }) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ExpertProfileScreen(
              user: mentor,
              userId: mentor.id,
              name: mentor.name,
              role: mentor.title,
              location: mentor.location,
              swapsCount: mentor.swapsCount,
              skillsCount: mentor.skillsCount,
              skillsOffer: mentor.skillsOffer,
              wantToLearn: mentor.skillsLearn,
            ),
          ),
        );
      },
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFF1F5F9),
              border: Border.all(
                color: const Color(0xFFEDE9FE),
                width: 2.5,
              ),
            ),
            child: ClipOval(
              child: CustomPaint(
                painter: IllustratedAvatarPainter(accentColor: mentor.avatarColor),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            mentor.name.split(' ').first,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF141A28),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpcomingSessionCard({
    required BuildContext context,
    required String month,
    required String day,
    required String title,
    required String time,
    required bool hasJoinButton,
    required VoidCallback onActionTap,
    VoidCallback? onCardTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onCardTap ?? onActionTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: const Color(0xFFE2E8F0),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFF1F5F9),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      month,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF7555F6),
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      day,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF141A28),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF141A28),
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.access_time_rounded,
                          size: 13,
                          color: Color(0xFF94A3B8),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            time,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onActionTap,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: hasJoinButton ? 16 : 13,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: hasJoinButton ? const Color(0xFF141927) : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: hasJoinButton
                        ? null
                        : Border.all(
                            color: const Color(0xFFE2E8F0),
                            width: 1.2,
                          ),
                  ),
                  child: Text(
                    hasJoinButton ? 'Join' : 'Details',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: hasJoinButton ? Colors.white : const Color(0xFF141A28),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeaturedDesignIllustration extends StatelessWidget {
  const _FeaturedDesignIllustration();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 210,
      height: 140,
      child: CustomPaint(
        painter: _MonitorIllustrationPainter(),
      ),
    );
  }
}

class _MonitorIllustrationPainter extends CustomPainter {
  const _MonitorIllustrationPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final blackStroke = Paint()
      ..color = const Color(0xFF141A28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final blackFill = Paint()
      ..color = const Color(0xFF141A28)
      ..style = PaintingStyle.fill;

    final blueScreenPaint = Paint()
      ..color = const Color(0xFF38BDF8)
      ..style = PaintingStyle.fill;

    final whiteFill = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final topY = h * 0.14;
    final leftNodeX = w * 0.28;
    final centerNodeX = w * 0.50;
    final rightNodeX = w * 0.72;

    canvas.drawLine(Offset(leftNodeX, topY), Offset(rightNodeX, topY), blackStroke);

    final diagPath = Path()
      ..moveTo(leftNodeX, topY)
      ..lineTo(centerNodeX, h * 0.26)
      ..lineTo(rightNodeX, topY);
    canvas.drawPath(diagPath, blackStroke);

    void drawAnchorNode(double x, double y) {
      final rect = Rect.fromCenter(center: Offset(x, y), width: 10, height: 10);
      canvas.drawRect(rect, whiteFill);
      canvas.drawRect(rect, blackStroke);
    }

    drawAnchorNode(leftNodeX, topY);
    drawAnchorNode(centerNodeX, topY);
    drawAnchorNode(rightNodeX, topY);

    final screenLeft = w * 0.16;
    final screenTop = h * 0.28;
    final screenWidth = w * 0.68;
    final screenHeight = h * 0.52;

    final monitorRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(screenLeft, screenTop, screenWidth, screenHeight),
      const Radius.circular(10),
    );

    canvas.drawRRect(monitorRRect, blueScreenPaint);
    canvas.drawRRect(monitorRRect, blackStroke);

    final penPath = Path()
      ..moveTo(centerNodeX - 18, screenTop + screenHeight * 0.70)
      ..lineTo(centerNodeX - 18, screenTop + screenHeight * 0.35)
      ..lineTo(centerNodeX, screenTop + screenHeight * 0.02)
      ..lineTo(centerNodeX + 18, screenTop + screenHeight * 0.35)
      ..lineTo(centerNodeX + 18, screenTop + screenHeight * 0.70)
      ..close();
    canvas.drawPath(penPath, blackFill);

    final whiteAccent = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(centerNodeX, screenTop + screenHeight * 0.14),
      Offset(centerNodeX, screenTop + screenHeight * 0.44),
      whiteAccent,
    );
    canvas.drawCircle(Offset(centerNodeX, screenTop + screenHeight * 0.34), 2.5, whiteFill);

    final handleRect = Rect.fromLTWH(
      centerNodeX - 7,
      screenTop + screenHeight * 0.68,
      14,
      screenHeight * 0.32,
    );
    canvas.drawRect(handleRect, blackFill);

    final standNeck = Rect.fromLTWH(
      centerNodeX - 8,
      screenTop + screenHeight,
      16,
      h * 0.08,
    );
    canvas.drawRect(standNeck, blackFill);

    final standBaseRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(centerNodeX, screenTop + screenHeight + h * 0.08 + 3),
        width: 68,
        height: 8,
      ),
      const Radius.circular(4),
    );
    canvas.drawRRect(standBaseRRect, blackFill);

    canvas.drawLine(
      Offset(screenLeft + 10, screenTop + screenHeight - 6),
      Offset(screenLeft + 26, screenTop + screenHeight - 6),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
