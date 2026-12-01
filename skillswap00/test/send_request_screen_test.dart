import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skillswap00/data/data.dart';
import 'package:skillswap00/resources/theme/app_theme.dart';
import 'package:skillswap00/screens/requests/send_request_screen.dart';

void main() {
  testWidgets(
    'SendRequestScreen adapts offered skills according to selected mentor from Firebase',
    (tester) async {
      final fakeUsers = _FakeUserRepository();
      final fakeSkills = _FakeSkillRepository(fakeUsers);
      final fakeSwaps = _FakeSwapRepository();

      AppState.instance.configureRepositories(
        users: fakeUsers,
        skills: fakeSkills,
        swaps: fakeSwaps,
      );
      AppState.instance.setCurrentUser(fakeUsers.currentUser);

      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;

      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: SendRequestScreen(
              recipientUser: fakeUsers.graceChen,
              recipientId: fakeUsers.graceChen.id,
              recipientName: fakeUsers.graceChen.name,
              offeringSkill: 'Advanced Prompt Engineering',
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Grace Chen wants Typography & Public Speaking.
        expect(find.text('Grace Chen'), findsOneWidget);
        expect(
          find.textContaining('Adapted for Grace (wants: Typography, Public Speaking)'),
          findsOneWidget,
        );
        expect(find.text('BEST MATCH'), findsOneWidget);
        expect(find.text('MENTOR WANTS'), findsOneWidget);
        expect(find.text('Public Speaking'), findsWidgets);

        // Switch mentor to David Kim (wants UI Design).
        await tester.tap(find.text('Change'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('David Kim'));
        await tester.pumpAndSettle();

        expect(find.text('David Kim'), findsOneWidget);
        expect(
          find.textContaining('Adapted for David (wants: UI Design)'),
          findsOneWidget,
        );
        // Public Speaking from Grace should no longer be shown in offer list.
        expect(find.text('Public Speaking'), findsNothing);
        expect(find.text('BEST MATCH'), findsOneWidget);

        // Switch mentor to Dr. Sophia Wang (empty skillsLearn -> catalog suggestions).
        await tester.tap(find.text('Change'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dr. Sophia Wang'));
        await tester.pumpAndSettle();

        expect(find.text('Dr. Sophia Wang'), findsOneWidget);
        expect(find.text('SUGGESTED'), findsWidgets);

        // Add a new skill via + Add Skill and verify mentor does not revert.
        await tester.tap(find.text('Add Skill'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextField).last,
          'Data Visualization',
        );
        await tester.tap(find.text('Add'));
        await tester.pumpAndSettle();

        expect(find.text('Dr. Sophia Wang'), findsOneWidget);
        expect(find.text('Data Visualization'), findsOneWidget);
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    },
  );
}

class _FakeUserRepository implements UserRepository {
  AppUser currentUser = const AppUser(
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
    skillsCount: 3,
    skillsOffer: [
      'UI Design & Prototyping',
      'Design Systems in Figma',
      'Typography & Editorial Layout',
    ],
    skillsLearn: ['Advanced Prompt Engineering'],
    bookmarkedSkills: [],
    createdAt: '2026-12-01T06:00:00',
  );

  final AppUser graceChen = const AppUser(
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
    skillsCount: 5,
    skillsOffer: [
      'Advanced Prompt Engineering',
      'Mandarin Chinese Tones & Pinyin',
      'GraphQL API Design',
    ],
    skillsLearn: ['Typography', 'Public Speaking'],
    bookmarkedSkills: [],
    createdAt: '2026-12-01T06:00:00',
  );

  final AppUser davidKim = const AppUser(
    id: 8,
    uid: 'usr_david',
    name: 'David Kim',
    email: 'david@example.com',
    role: 'Mentor',
    title: 'Staff Mobile Engineer',
    bio: '',
    location: 'Seattle, WA',
    avatarColorHex: '#3B82F6',
    avatarUrl: '',
    goal: 'both',
    experienceLevel: 'Expert',
    status: 'Active',
    isVerified: true,
    isOnline: true,
    rating: 4.91,
    swapsCount: 21,
    skillsCount: 4,
    skillsOffer: ['Flutter & Dart', 'React Native'],
    skillsLearn: ['UI Design'],
    bookmarkedSkills: [],
    createdAt: '2026-12-01T06:00:00',
  );

  final AppUser sophiaWang = const AppUser(
    id: 12,
    uid: 'usr_sophia',
    name: 'Dr. Sophia Wang',
    email: 'sophia@example.com',
    role: 'Senior Mentor',
    title: 'AI & Data Scientist',
    bio: '',
    location: 'Palo Alto, CA',
    avatarColorHex: '#F59E0B',
    avatarUrl: '',
    goal: 'teach',
    experienceLevel: 'Expert',
    status: 'Active',
    isVerified: true,
    isOnline: true,
    rating: 4.98,
    swapsCount: 19,
    skillsCount: 2,
    skillsOffer: ['Python & Machine Learning', 'Data Science'],
    skillsLearn: [],
    bookmarkedSkills: [],
    createdAt: '2026-12-01T06:00:00',
  );

  List<AppUser> get _all => [currentUser, graceChen, davidKim, sophiaWang];

  @override
  Future<AppUser> getUserById(int id) async {
    return _all.firstWhere((u) => u.id == id);
  }

  @override
  Future<List<AppUser>> getUsers({
    bool mentorsOnly = false,
    int? excludeUserId,
    String? status,
    String? role,
    String? query,
    String? category,
  }) async {
    return _all.where((u) => u.id != excludeUserId).toList();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSkillRepository implements SkillRepository {
  final _FakeUserRepository _users;
  _FakeSkillRepository(this._users);
  @override
  Future<List<SkillModel>> getSkills({
    int? userId,
    int? categoryId,
    String? categoryName,
    String? approvalStatus,
    bool featuredOnly = false,
    String? query,
  }) async {
    return const [
      SkillModel(
        id: 1,
        uid: 'sk_1',
        categoryId: 1,
        categoryName: 'Design',
        title: 'UX Research',
        description: 'User research',
        level: 'Intermediate',
        sessionsFormat: '3 Sessions',
        iconKey: 'search',
        tagLabel: 'DESIGN',
        tagBgHex: '#F3E8FF',
        tagTextHex: '#7555F6',
        requestedByUserId: 2,
        requesterName: 'Sarah Jenkins',
        approvalStatus: 'Approved',
        isFeatured: false,
        isBookmarked: false,
        createdAt: '2026-12-01T06:00:00',
      ),
      SkillModel(
        id: 2,
        uid: 'sk_2',
        categoryId: 3,
        categoryName: 'Marketing',
        title: 'Content Strategy & SEO',
        description: 'SEO',
        level: 'Intermediate',
        sessionsFormat: '3 Sessions',
        iconKey: 'campaign',
        tagLabel: 'MARKETING',
        tagBgHex: '#FEF3C7',
        tagTextHex: '#D97706',
        requestedByUserId: 10,
        requesterName: 'Sophia Patel',
        approvalStatus: 'Approved',
        isFeatured: false,
        isBookmarked: false,
        createdAt: '2026-12-01T06:00:00',
      ),
    ];
  }

  @override
  Future<void> addUserSkill({
    required int userId,
    required String skillName,
    required String relationType,
  }) async {
    if (relationType == 'offer' && userId == _users.currentUser.id) {
      _users.currentUser = _users.currentUser.copyWith(
        skillsOffer: [skillName, ..._users.currentUser.skillsOffer],
      );
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSwapRepository implements SwapRepository {
  @override
  Future<SwapRequestModel> createSwap({
    required int senderId,
    required int recipientId,
    required String offeredSkill,
    required String wantedSkill,
    String personalNote = '',
  }) async {
    return SwapRequestModel(
      id: 99,
      uid: 'swp_99',
      senderId: senderId,
      senderName: 'Alex Johnson',
      senderTitle: 'Product Designer',
      senderRating: 4.8,
      recipientId: recipientId,
      recipientName: 'Mentor',
      recipientTitle: 'Mentor',
      recipientRating: 4.9,
      offeredSkill: offeredSkill,
      wantedSkill: wantedSkill,
      personalNote: personalNote,
      status: 'Pending',
      createdAt: '2026-12-01T06:00:00',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
