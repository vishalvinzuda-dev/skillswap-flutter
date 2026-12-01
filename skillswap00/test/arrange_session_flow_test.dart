import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skillswap00/data/data.dart';
import 'package:skillswap00/resources/theme/app_theme.dart';
import 'package:skillswap00/screens/requests/my_requests_screen.dart';
import 'package:skillswap00/screens/sessions/arrange_session_screen.dart';
import 'package:skillswap00/screens/sessions/session_details_screen.dart';

void main() {
  testWidgets(
    'MyRequestsScreen navigates to ArrangeSessionScreen and saves session to Firebase',
    (tester) async {
      final fakeUsers = _FakeUsers();
      final fakeSwaps = _FakeSwaps();
      final fakeSessions = _FakeSessions();

      AppState.instance.configureRepositories(
        users: fakeUsers,
        swaps: fakeSwaps,
        sessions: fakeSessions,
      );
      AppState.instance.setCurrentUser(fakeUsers.alex);

      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;

      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const MyRequestsScreen(initialTabIndex: 1),
          ),
        );
        await tester.pumpAndSettle();

        // Accepted outgoing swap shows "Arrange & Schedule Session" instead of auto-creating.
        expect(find.text('Arrange & Schedule Session'), findsOneWidget);
        expect(fakeSessions.createdCount, 0);

        await tester.tap(find.text('Arrange & Schedule Session'));
        await tester.pumpAndSettle();

        expect(find.byType(ArrangeSessionScreen), findsOneWidget);
        expect(find.text('Arrange Session'), findsOneWidget);
        expect(find.text('Grace Chen'), findsOneWidget);

        // Pick 04:30 PM, 90 min, and save.
        await tester.ensureVisible(find.text('04:30 PM'));
        await tester.tap(find.text('04:30 PM'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('90 min'));
        await tester.tap(find.text('90 min'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Confirm & Schedule Session'));
        await tester.pumpAndSettle();

        expect(fakeSessions.createdCount, 1);
        expect(fakeSessions.lastCreated!.startTime, '04:30 PM');
        expect(fakeSessions.lastCreated!.durationMinutes, 90);
        expect(fakeSessions.lastCreated!.platform, 'Jitsi Meet');
        expect(fakeSessions.lastCreated!.swapRequestId, 10);
        expect(find.byType(SessionDetailsScreen), findsOneWidget);
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    },
  );
}

class _FakeUsers implements UserRepository {
  final AppUser alex = const AppUser(
    id: 3,
    uid: 'usr_alex',
    name: 'Alex Johnson',
    email: 'alex@example.com',
    role: 'Learner',
    title: 'Product Designer',
    bio: '',
    location: 'Austin, TX',
    avatarColorHex: '#7555F6',
    avatarUrl: '',
    goal: 'both',
    experienceLevel: 'Intermediate',
    status: 'Active',
    isVerified: true,
    isOnline: true,
    rating: 4.8,
    swapsCount: 6,
    skillsCount: 2,
    skillsOffer: ['UI Design'],
    skillsLearn: ['Prompt Engineering'],
    bookmarkedSkills: [],
    createdAt: '2026-12-01T06:00:00',
  );

  final AppUser grace = const AppUser(
    id: 20,
    uid: 'usr_grace',
    name: 'Grace Chen',
    email: 'grace@example.com',
    role: 'Mentor',
    title: 'AI & Mandarin Instructor',
    bio: '',
    location: 'San Francisco, CA',
    avatarColorHex: '#4F46E5',
    avatarUrl: '',
    goal: 'both',
    experienceLevel: 'Expert',
    status: 'Active',
    isVerified: true,
    isOnline: true,
    rating: 4.95,
    swapsCount: 18,
    skillsCount: 3,
    skillsOffer: ['Advanced Prompt Engineering'],
    skillsLearn: ['UI Design'],
    bookmarkedSkills: [],
    createdAt: '2026-12-01T06:00:00',
  );

  @override
  Future<AppUser> getUserById(int id) async => id == 3 ? alex : grace;

  @override
  Future<List<AppUser>> getUsers({
    bool mentorsOnly = false,
    int? excludeUserId,
    String? status,
    String? role,
    String? query,
    String? category,
  }) async {
    return [alex, grace].where((u) => u.id != excludeUserId).toList();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSwaps implements SwapRepository {
  final SwapRequestModel acceptedSwap = const SwapRequestModel(
    id: 10,
    uid: 'swp_10',
    senderId: 3,
    recipientId: 20,
    senderName: 'Alex Johnson',
    senderTitle: 'Product Designer',
    senderRating: 4.8,
    recipientName: 'Grace Chen',
    recipientTitle: 'AI & Mandarin Instructor',
    recipientRating: 4.95,
    offeredSkill: 'UI Design',
    wantedSkill: 'Advanced Prompt Engineering',
    personalNote: 'Looking forward to learning!',
    status: 'Accepted',
    createdAt: '2026-12-01T06:00:00',
  );

  @override
  Future<List<SwapRequestModel>> getSwaps({
    int? userId,
    String direction = 'all',
    String? status,
    bool all = false,
  }) async {
    if (direction == 'incoming') return [];
    return [acceptedSwap];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSessions implements SessionRepository {
  final List<SessionModel> _items = [];
  int createdCount = 0;
  SessionModel? lastCreated;

  @override
  Future<List<SessionModel>> getSessions({
    int? userId,
    String? month,
    String? status,
    bool all = false,
  }) async {
    return List<SessionModel>.from(_items);
  }

  @override
  Future<SessionModel> getSessionDetails(int sessionId) async {
    return _items.firstWhere((s) => s.id == sessionId);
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
    String platform = 'Jitsi Meet',
    String notes = '',
    String highlightColorHex = '#7555F6',
    String? meetingRoom,
  }) async {
    createdCount++;
    final created = SessionModel(
      id: 100 + createdCount,
      uid: 'ses_${100 + createdCount}',
      swapRequestId: swapRequestId,
      hostUserId: hostUserId,
      guestUserId: guestUserId,
      hostName: 'Alex Johnson',
      hostTitle: 'Product Designer',
      guestName: 'Grace Chen',
      guestTitle: 'AI & Mandarin Instructor',
      title: title,
      sessionDate: sessionDate,
      startTime: startTime,
      timeRange: timeRange,
      durationMinutes: durationMinutes,
      platform: platform,
      status: 'Confirmed',
      highlightColorHex: '#7555F6',
      notes: notes,
    );
    _items.add(created);
    lastCreated = created;
    return created;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
