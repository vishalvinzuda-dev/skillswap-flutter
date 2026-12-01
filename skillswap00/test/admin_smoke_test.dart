import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skillswap00/data/data.dart';
import 'package:skillswap00/resources/theme/app_theme.dart';
import 'package:skillswap00/screens/admin/admin_activity_log_screen.dart';
import 'package:skillswap00/screens/admin/admin_category_management_screen.dart';
import 'package:skillswap00/screens/admin/admin_swaps_management_screen.dart';
import 'package:skillswap00/screens/auth/login_screen.dart';

void main() {
  testWidgets('Full Admin flow from LoginScreen works on mobile viewport with AppTheme.lightTheme', (tester) async {
    AppState.instance.configureRepositories(
      auth: _FakeAuthRepository(),
      users: _FakeUserRepository(),
      categories: _FakeCategoryRepository(),
      skills: _FakeSkillRepository(),
      admin: _FakeAdminRepository(),
    );

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    HttpOverrides.global = _FakeApiHttpOverrides();

    await tester.pumpWidget(MaterialApp(theme: AppTheme.lightTheme, home: const LoginScreen()));
    await tester.pumpAndSettle();

    // Tap "Login as Admin"
    await tester.tap(find.text('Login as Admin'));
    await tester.pumpAndSettle();

    // First page of Admin after login
    expect(find.text('Admin Dashboard'), findsOneWidget);
    expect(find.text('13'), findsOneWidget);

    // Tap StatCard "Total Users" -> navigates to Users tab
    await tester.tap(find.text('Total Users'));
    await tester.pumpAndSettle();
    expect(find.text('User Details'), findsOneWidget);
    expect(find.text('Sarah Jenkins'), findsOneWidget);
    expect(find.text('Add'), findsWidgets);

    // Tap back to Home tab
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Admin Dashboard'), findsOneWidget);

    // Tap "View All" on Recent Activity
    await tester.tap(find.text('View All'));
    await tester.pumpAndSettle();
    expect(find.text('Activity Log'), findsOneWidget);

    // Pop back to AdminDashboard
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Admin Dashboard'), findsOneWidget);

    // Tap Users tab -> User Settings -> back -> Add User sheet
    await tester.tap(find.text('Users'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sarah Jenkins'));
    await tester.pumpAndSettle();
    expect(find.text('User Settings'), findsOneWidget);
    await tester.tap(find.text('User Details'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add').first);
    await tester.pumpAndSettle();
    expect(find.text('Create New User'), findsWidgets);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Tap Skills tab -> Add Skill sheet
    await tester.tap(find.text('Skills'));
    await tester.pumpAndSettle();
    expect(find.text('Skill Requests'), findsOneWidget);
    expect(find.text('Advanced Prompt Engineering'), findsOneWidget);
    await tester.tap(find.text('Add').last);
    await tester.pumpAndSettle();
    expect(find.text('Create Skill'), findsWidgets);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Tap Settings tab
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('john@skillswap.com'), findsOneWidget);

    // Tap '+' Quick Actions button
    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await tester.pumpAndSettle();
    expect(find.text('Quick Admin Actions'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Secondary admin screens
    await tester.pumpWidget(MaterialApp(key: const ValueKey('act'), theme: AppTheme.lightTheme, home: const AdminActivityLogScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Activity Log'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(key: const ValueKey('cat'), theme: AppTheme.lightTheme, home: const AdminCategoryManagementScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Category Management'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(key: const ValueKey('swp'), theme: AppTheme.lightTheme, home: const AdminSwapsManagementScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Swaps & Sessions CRUD'), findsOneWidget);
  });
}

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<AppUser> login({
    required String email,
    required String password,
    bool requireAdmin = false,
  }) async {
    return const AppUser(
      id: 1,
      uid: 'usr_admin',
      name: 'John Admin',
      email: 'john@skillswap.com',
      role: 'Admin',
      title: 'Platform Administrator',
      bio: 'Admin',
      location: 'San Francisco, CA',
      avatarColorHex: '#7555F6',
      avatarUrl: '',
      goal: 'both',
      experienceLevel: 'Intermediate',
      status: 'Active',
      isVerified: true,
      isOnline: true,
      rating: 5,
      swapsCount: 0,
      skillsCount: 0,
      skillsOffer: [],
      skillsLearn: [],
      bookmarkedSkills: [],
      createdAt: '2026-12-01 06:00:00',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUserRepository implements UserRepository {
  @override
  Future<List<AppUser>> getUsers({
    bool mentorsOnly = false,
    int? excludeUserId,
    String? status,
    String? role,
    String? query,
    String? category,
  }) async {
    return const [
      AppUser(
        id: 2,
        uid: 'usr_sarah',
        name: 'Sarah Jenkins',
        email: 'sarah.j@uxdesign.com',
        role: 'Senior Mentor',
        title: 'Senior UI Designer',
        bio: 'Bio',
        location: 'San Francisco, CA',
        avatarColorHex: '#38BDF8',
        avatarUrl: '',
        goal: 'both',
        experienceLevel: 'Intermediate',
        status: 'Active',
        isVerified: true,
        isOnline: true,
        rating: 4.95,
        swapsCount: 24,
        skillsCount: 0,
        skillsOffer: ['UI Design'],
        skillsLearn: ['French'],
        bookmarkedSkills: [],
        createdAt: '2026-12-01 06:00:00',
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCategoryRepository implements CategoryRepository {
  @override
  Future<List<CategoryModel>> getCategories({
    bool activeOnly = false,
    String? query,
  }) async {
    return [
      const CategoryModel(
        id: 1,
        uid: 'cat_design',
        name: 'Design',
        slug: 'design',
        description: 'UI/UX and Figma',
        iconKey: 'palette',
        colorHex: '#7555F6',
        isActive: true,
        sortOrder: 1,
        skillsCount: 6,
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSkillRepository implements SkillRepository {
  @override
  Future<List<SkillModel>> getSkills({
    int? userId,
    int? categoryId,
    String? categoryName,
    String? approvalStatus,
    bool featuredOnly = false,
    String? query,
  }) async {
    return [
      const SkillModel(
        id: 14,
        uid: 'sk_prompt_eng',
        categoryId: 2,
        categoryName: 'Development',
        title: 'Advanced Prompt Engineering',
        description: 'LLM optimization and RAG',
        level: 'Advanced',
        sessionsFormat: '4 Sessions • 1 hr each',
        iconKey: 'psychology',
        tagLabel: 'AI & TECH',
        tagBgHex: '#E0F2FE',
        tagTextHex: '#0284C7',
        requestedByUserId: 3,
        requesterName: 'Alex Johnson',
        approvalStatus: 'Pending',
        isFeatured: false,
        isBookmarked: false,
        createdAt: '2026-12-01 06:00:00',
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAdminRepository implements AdminRepository {
  @override
  Future<AdminDashboardData> getDashboard() async {
    return const AdminDashboardData(
      stats: AdminStats(
        totalUsers: 13,
        activeSwaps: 5,
        totalMentors: 9,
        newSignups: 2,
        activeToday: 10,
        pendingSkills: 1,
        totalCategories: 8,
        totalSessions: 7,
      ),
      recentActivities: [],
      announcements: [],
      settings: PlatformSettingsModel(
        maintenanceMode: false,
        pushNotifications: true,
        emailAlerts: false,
        adminEmail: 'john@skillswap.com',
      ),
    );
  }

  @override
  Future<List<ActivityLogModel>> getActivityLogs({String type = 'All'}) async => const [];

  @override
  Future<PlatformSettingsModel> getSettings() async {
    return const PlatformSettingsModel(
      maintenanceMode: false,
      pushNotifications: true,
      emailAlerts: false,
      adminEmail: 'john@skillswap.com',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeApiHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeHttpClient();
}

class _FakeHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _FakeHttpClientRequest(url);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  final Uri url;
  _FakeHttpClientRequest(this.url);

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  int contentLength = -1;

  @override
  bool persistentConnection = true;

  @override
  Encoding encoding = utf8;

  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }

  @override
  void add(List<int> data) {}

  @override
  Future<HttpClientResponse> close() async {
    final p = url.toString();
    dynamic data;
    if (p.contains('auth.php') && p.contains('login')) {
      data = {
        'user': {
          'id': 1,
          'uid': 'usr_admin',
          'name': 'John Admin',
          'email': 'john@skillswap.com',
          'role': 'Admin',
          'title': 'Platform Administrator',
          'bio': 'Admin',
          'location': 'San Francisco, CA',
          'avatar_color': '#7555F6',
          'status': 'Active',
          'is_verified': true,
          'is_online': true,
          'rating': 5.0,
          'swaps_count': 0,
          'skills_offer': [],
          'skills_learn': [],
          'bookmarked_skills': [],
          'created_at': '2026-12-01 06:00:00',
        },
        'token': 'test_token',
      };
    } else if (p.contains('admin.php') && p.contains('dashboard')) {
      data = {
        'stats': {
          'total_users': 13,
          'active_swaps': 5,
          'total_mentors': 9,
          'new_signups': 2,
          'active_today': 10,
          'pending_skills': 1,
          'total_categories': 8,
          'total_sessions': 7,
        },
        'recent_activities': [
          {
            'id': 1,
            'actor_user_id': 2,
            'activity_type': 'user',
            'title': 'New user registered',
            'subtitle': 'Alex Johnson joined',
            'details': 'From Austin, TX',
            'created_at': '2026-12-01 06:00:00',
          }
        ],
        'announcements': [],
        'settings': {
          'maintenance_mode': false,
          'push_notifications': true,
          'email_alerts': false,
          'admin_email': 'john@skillswap.com',
        },
      };
    } else if (p.contains('admin.php') && p.contains('activity_logs')) {
      data = [
        {
          'id': 1,
          'actor_user_id': 2,
          'activity_type': 'user',
          'title': 'New user registered',
          'subtitle': 'Alex Johnson joined',
          'details': 'From Austin, TX',
          'created_at': '2026-12-01 06:00:00',
        }
      ];
    } else if (p.contains('admin.php') && p.contains('settings')) {
      data = {
        'maintenance_mode': false,
        'push_notifications': true,
        'email_alerts': false,
        'admin_email': 'john@skillswap.com',
      };
    } else if (p.contains('users.php')) {
      data = [
        {
          'id': 2,
          'uid': 'usr_sarah',
          'name': 'Sarah Jenkins',
          'email': 'sarah.j@uxdesign.com',
          'role': 'Senior Mentor',
          'title': 'Senior UI Designer',
          'bio': 'Bio',
          'location': 'San Francisco, CA',
          'avatar_color': '#38BDF8',
          'status': 'Active',
          'is_verified': true,
          'is_online': true,
          'rating': 4.95,
          'swaps_count': 24,
          'skills_offer': ['UI Design'],
          'skills_learn': ['French'],
          'bookmarked_skills': [],
          'created_at': '2026-12-01 06:00:00',
        }
      ];
    } else if (p.contains('skills.php')) {
      data = [
        {
          'id': 14,
          'uid': 'sk_prompt_eng',
          'category_id': 2,
          'category_name': 'Development',
          'title': 'Advanced Prompt Engineering',
          'description': 'LLM optimization and RAG',
          'level': 'Advanced',
          'sessions_format': '4 Sessions • 1 hr each',
          'icon_key': 'psychology',
          'tag_label': 'AI & TECH',
          'tag_bg_hex': '#E0F2FE',
          'tag_text_hex': '#0284C7',
          'requested_by_user_id': 3,
          'requester_name': 'Alex Johnson',
          'approval_status': 'Pending',
          'is_featured': false,
          'is_bookmarked': false,
          'created_at': '2026-12-01 06:00:00',
        }
      ];
    } else if (p.contains('categories.php')) {
      data = [
        {
          'id': 1,
          'uid': 'cat_design',
          'name': 'Design',
          'slug': 'design',
          'description': 'UI/UX and Figma',
          'icon_key': 'palette',
          'color_hex': '#7555F6',
          'is_active': true,
          'sort_order': 1,
          'skills_count': 6,
        }
      ];
    } else {
      data = [];
    }
    return _FakeHttpClientResponse(jsonEncode({'success': true, 'data': data}));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientResponse extends Stream<List<int>> implements HttpClientResponse {
  final List<int> _bytes;
  _FakeHttpClientResponse(String body) : _bytes = utf8.encode(body);

  @override
  int get statusCode => 200;

  @override
  String get reasonPhrase => 'OK';

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([_bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
