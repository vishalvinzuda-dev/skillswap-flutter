import 'package:flutter/foundation.dart';
import 'models/app_user.dart';
import 'repositories/mysql_repositories.dart';
import 'repositories/repositories.dart';
import 'services/api_client.dart';

class OnboardingDraft {
  String goal = 'both';
  List<String> interests = ['UI Design', 'Public Speaking', 'Data Science'];
  String level = 'Intermediate';
  String name = '';
  String location = '';
  String email = '';
}

/// Central application state & dependency container.
/// Swapping from MySQL to Firebase only requires replacing the repository
/// implementations wired here.
class AppState extends ChangeNotifier {
  AppState._() {
    final api = ApiClient();
    auth = MySqlAuthRepository(api);
    users = MySqlUserRepository(api);
    categories = MySqlCategoryRepository(api);
    skills = MySqlSkillRepository(api);
    swaps = MySqlSwapRepository(api);
    sessions = MySqlSessionRepository(api);
    admin = MySqlAdminRepository(api);
  }

  static final AppState instance = AppState._();

  late final AuthRepository auth;
  late final UserRepository users;
  late final CategoryRepository categories;
  late final SkillRepository skills;
  late final SwapRepository swaps;
  late final SessionRepository sessions;
  late final AdminRepository admin;

  final OnboardingDraft onboardingDraft = OnboardingDraft();

  AppUser? _currentUser;
  int _dataVersion = 0;

  AppUser? get currentUser => _currentUser;
  int get currentUserId => _currentUser?.id ?? 0;
  int get dataVersion => _dataVersion;
  bool get isLoggedIn => _currentUser != null;

  void notifyDataChanged() {
    _dataVersion++;
    notifyListeners();
  }

  Future<AppUser> login({
    required String email,
    required String password,
    bool requireAdmin = false,
  }) async {
    final user = await auth.login(
      email: email,
      password: password,
      requireAdmin: requireAdmin,
    );
    _currentUser = user;
    notifyDataChanged();
    return user;
  }

  Future<AppUser> signup({
    required String name,
    required String email,
    required String password,
    String? location,
    String? goal,
    String? experienceLevel,
    List<String>? interests,
  }) async {
    final user = await auth.signup(
      name: name,
      email: email,
      password: password,
      location: location ?? onboardingDraft.location,
      goal: goal ?? onboardingDraft.goal,
      experienceLevel: experienceLevel ?? onboardingDraft.level,
      interests: interests ?? onboardingDraft.interests,
    );
    _currentUser = user;
    notifyDataChanged();
    return user;
  }

  Future<void> refreshCurrentUser() async {
    final current = _currentUser;
    if (current == null) return;
    _currentUser = await users.getUserById(current.id);
    notifyDataChanged();
  }

  void setCurrentUser(AppUser user) {
    _currentUser = user;
    notifyDataChanged();
  }

  void logout() {
    _currentUser = null;
    notifyDataChanged();
  }
}
