import 'package:flutter/material.dart';
import '../../../data/data.dart';
import '../../admin/admin_panel_screen.dart';
import '../../auth/login_screen.dart';
import '../../mentors/ui_designers_screen.dart';
import '../../profile/edit_profile_screen.dart';
import '../../requests/my_requests_screen.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({super.key});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  int _pendingRequestsCount = 0;

  @override
  void initState() {
    super.initState();
    AppState.instance.addListener(_onStateChanged);
    _loadPendingCount();
  }

  @override
  void dispose() {
    AppState.instance.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) {
      setState(() {});
      _loadPendingCount();
    }
  }

  Future<void> _loadPendingCount() async {
    final uid = AppState.instance.currentUserId;
    if (uid <= 0) return;
    try {
      final incoming = await AppState.instance.swaps.getSwaps(
        userId: uid,
        direction: 'incoming',
        status: 'Pending',
      );
      if (mounted) {
        setState(() => _pendingRequestsCount = incoming.length);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final user = AppState.instance.currentUser;
    final displayName = user?.name ?? 'Guest User';
    final displayLocation = (user?.location.isNotEmpty ?? false)
        ? user!.location
        : (user?.email ?? 'Remote');
    final swapsCount = user?.swapsCount ?? 0;
    final offerSkills = user?.skillsOffer ?? const <String>[];
    final learnSkills = user?.skillsLearn ?? const <String>[];
    final savedSkills = user?.bookmarkedSkills ?? const <String>[];
    final skillsCount = offerSkills.length + learnSkills.length;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          await AppState.instance.refreshCurrentUser();
          await _loadPendingCount();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 120),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Profile',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF141A28),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const MyRequestsScreen(),
                          ),
                        );
                      },
                      child: Stack(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFF1F5F9),
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.notifications_none_rounded,
                              color: Color(0xFF141A28),
                              size: 20,
                            ),
                          ),
                          if (_pendingRequestsCount > 0)
                            Positioned(
                              right: 4,
                              top: 4,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Color(0xFFEF4444),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF7555F6),
                        width: 3,
                      ),
                    ),
                    child: CircleAvatar(
                      backgroundColor: user?.avatarColor ?? const Color(0xFF38BDF8),
                      child: const Icon(Icons.person, color: Colors.white, size: 60),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF7555F6),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(
                      Icons.verified_rounded,
                      color: Colors.white,
                      size: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                displayName,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF141A28),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 14,
                    color: Color(0xFF94A3B8),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    displayLocation,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFF1F5F9), width: 1.5),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            '$swapsCount',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF141A28),
                            ),
                          ),
                          const Text(
                            'SWAPS',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(
                      height: 30,
                      child: VerticalDivider(
                        color: Color(0xFFF1F5F9),
                        thickness: 1.5,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            '$skillsCount',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF141A28),
                            ),
                          ),
                          const Text(
                            'SKILLS',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              _buildSectionHeader('Skills I Offer', Icons.chevron_left_rounded),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: offerSkills.isEmpty
                      ? const Text(
                          'No offered skills added yet. Tap Edit Profile to add.',
                          style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                        )
                      : Wrap(
                          spacing: 8,
                          runSpacing: 12,
                          children: offerSkills.map((s) => _buildSkillChip(s, true)).toList(),
                        ),
                ),
              ),
              const SizedBox(height: 24),
              _buildSectionHeader('Want to Learn', Icons.chevron_left_rounded),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: learnSkills.isEmpty
                      ? const Text(
                          'No learning goals added yet. Tap Edit Profile to add.',
                          style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                        )
                      : Wrap(
                          spacing: 8,
                          runSpacing: 12,
                          children: learnSkills.map((s) => _buildSkillChip(s, false)).toList(),
                        ),
                ),
              ),
              if (savedSkills.isNotEmpty) ...[
                const SizedBox(height: 24),
                _buildSectionHeader('Saved Skills', Icons.bookmark_border_rounded),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 12,
                      children: savedSkills
                          .map(
                            (s) => GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => UIDesignersScreen(skillCategory: s),
                                  ),
                                );
                              },
                              child: _buildSkillChip(s, false),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 32),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const EditProfileScreen(),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.edit_outlined,
                      color: Colors.white,
                      size: 18,
                    ),
                    label: const Text(
                      'Edit Profile',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF141927),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const MyRequestsScreen(),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.swap_horiz_rounded,
                      color: Color(0xFF4F46E5),
                      size: 20,
                    ),
                    label: Text(
                      _pendingRequestsCount > 0
                          ? 'My Swap Requests ($_pendingRequestsCount Pending)'
                          : 'My Swap Requests',
                      style: const TextStyle(
                        color: Color(0xFF4F46E5),
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(
                        color: Color(0xFFE2E8F0),
                        width: 1.5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (user?.isAdmin == true) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AdminPanelScreen(),
                          ),
                        );
                      },
                      icon: const Icon(
                        Icons.admin_panel_settings_rounded,
                        color: Color(0xFF7555F6),
                        size: 20,
                      ),
                      label: const Text(
                        'Admin Dashboard',
                        style: TextStyle(
                          color: Color(0xFF141A28),
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF1F5F9),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(
                            color: Color(0xFFE2E8F0),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      AppState.instance.logout();
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                        (route) => false,
                      );
                    },
                    icon: const Icon(
                      Icons.logout_rounded,
                      color: Color(0xFFEF4444),
                      size: 18,
                    ),
                    label: const Text(
                      'Log Out',
                      style: TextStyle(
                        color: Color(0xFFEF4444),
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFFECACA), width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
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

  Widget _buildSectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF141A28),
            ),
          ),
          Icon(icon, color: const Color(0xFF7555F6)),
        ],
      ),
    );
  }

  Widget _buildSkillChip(String label, bool isPrimary) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: isPrimary
            ? const Color(0xFF7555F6).withValues(alpha: 0.1)
            : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isPrimary
              ? const Color(0xFF7555F6).withValues(alpha: 0.3)
              : const Color(0xFFF1F5F9),
          width: 1.5,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isPrimary ? const Color(0xFF7555F6) : const Color(0xFF64748B),
        ),
      ),
    );
  }
}
