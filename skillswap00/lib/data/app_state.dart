import 'package:flutter/foundation.dart';
import 'models/app_user.dart';
import 'repositories/repositories.dart';
import 'repositories/rtdb_repositories.dart';

class OnboardingDraft {
  String goal = 'both';
  List<String> interests = ['UI Design', 'Public Speaking', 'Data Science'];
  String level = 'Intermediate';
  String name = '';
  String location = '';
  String email = '';
}

/// Central application state & dependency container backed by Firebase Realtime Database.
class AppState extends ChangeNotifier {
  AppState._() {
    auth = RtdbAuthRepository();
    users = RtdbUserRepository();
    categories = RtdbCategoryRepository();
    skills = RtdbSkillRepository();
    swaps = RtdbSwapRepository();
    sessions = RtdbSessionRepository();
    admin = RtdbAdminRepository();
  }

  static final AppState instance = AppState._();

  late AuthRepository auth;
  late UserRepository users;
  late CategoryRepository categories;
  late SkillRepository skills;
  late SwapRepository swaps;
  late SessionRepository sessions;
  late AdminRepository admin;

  @visibleForTesting
  void configureRepositories({
    AuthRepository? auth,
    UserRepository? users,
    CategoryRepository? categories,
    SkillRepository? skills,
    SwapRepository? swaps,
    SessionRepository? sessions,
    AdminRepository? admin,
  }) {
    if (auth != null) this.auth = auth;
    if (users != null) this.users = users;
    if (categories != null) this.categories = categories;
    if (skills != null) this.skills = skills;
    if (swaps != null) this.swaps = swaps;
    if (sessions != null) this.sessions = sessions;
    if (admin != null) this.admin = admin;
  }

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
    final uid = currentUserId;
    _currentUser = null;
    notifyDataChanged();
    if (uid > 0) {
      auth.logout(uid).catchError((_) {});
    }
  }
}
