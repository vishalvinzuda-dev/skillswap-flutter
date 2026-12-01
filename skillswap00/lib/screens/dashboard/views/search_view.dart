import 'package:flutter/material.dart';
import '../../../data/data.dart';
import '../../mentors/expert_profile_screen.dart';
import '../../mentors/find_mentor_screen.dart';
import '../../mentors/ui_designers_screen.dart';
import '../../skills/top_categories_screen.dart';

class SearchView extends StatefulWidget {
  const SearchView({super.key});

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  final _searchController = TextEditingController();
  bool _isLoading = true;
  int _categoriesCount = 0;
  int _skillsCount = 0;
  List<String> _recentSearches = [];
  List<SkillModel> _suggestedSkills = [];
  List<AppUser> _matchingMentors = [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    AppState.instance.addListener(_onStateChanged);
    _loadData();
  }

  @override
  void dispose() {
    AppState.instance.removeListener(_onStateChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onStateChanged() {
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
          query: _query.isEmpty ? null : _query,
        ),
        if (uid > 0)
          state.skills.getRecentSearches(uid)
        else
          Future.value(<String>[]),
        if (_query.isNotEmpty)
          state.users.getUsers(
            mentorsOnly: true,
            excludeUserId: uid > 0 ? uid : null,
            query: _query,
          )
        else
          Future.value(<AppUser>[]),
      ]);

      if (!mounted) return;
      final cats = results[0] as List<CategoryModel>;
      final skills = results[1] as List<SkillModel>;
      final recent = results[2] as List<String>;
      final mentors = results[3] as List<AppUser>;

      setState(() {
        _categoriesCount = cats.length;
        _skillsCount = cats.fold<int>(0, (sum, c) => sum + c.skillsCount);
        _suggestedSkills = skills;
        _recentSearches = recent;
        _matchingMentors = mentors;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _submitSearch(String value) async {
    final trimmed = value.trim();
    setState(() => _query = trimmed);
    final uid = AppState.instance.currentUserId;
    if (trimmed.isNotEmpty && uid > 0) {
      await AppState.instance.skills.saveRecentSearch(uid, trimmed);
    }
    await _loadData();
  }

  Future<void> _removeRecent(String queryText) async {
    final uid = AppState.instance.currentUserId;
    if (uid <= 0) return;
    await AppState.instance.skills.clearRecentSearches(uid, queryText: queryText);
    await _loadData();
  }

  Future<void> _clearAllRecent() async {
    final uid = AppState.instance.currentUserId;
    if (uid <= 0) return;
    await AppState.instance.skills.clearRecentSearches(uid);
    setState(() => _recentSearches = []);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFF1F5F9),
                      width: 1.5,
                    ),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onSubmitted: _submitSearch,
                    onChanged: (v) {
                      setState(() => _query = v.trim());
                      _loadData();
                    },
                    decoration: InputDecoration(
                      hintText: 'Search skills or mentors...',
                      hintStyle: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 14,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: Color(0xFF94A3B8),
                        size: 20,
                      ),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF94A3B8)),
                              onPressed: () {
                                _searchController.clear();
                                _submitSearch('');
                              },
                            )
                          : Padding(
                              padding: const EdgeInsets.all(6),
                              child: GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => const FindMentorScreen()),
                                  );
                                },
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF7555F6),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.tune_rounded,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                ),
                              ),
                            ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ),

              // Top Categories Banner
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                child: GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TopCategoriesScreen(),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F0FF),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xFF7555F6).withValues(alpha: 0.15),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF7555F6),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.grid_view_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Explore Top Categories',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF141A28),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$_categoriesCount Categories • $_skillsCount Skills',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFF7555F6),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // Find Mentor Banner
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                child: GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const FindMentorScreen(),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xFFE2E8F0),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.school_rounded,
                            color: Color(0xFF4F46E5),
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Find Top Mentors',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF141A28),
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Level up your skills today with vetted experts',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFF94A3B8),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              if (_recentSearches.isNotEmpty && _query.isEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Recent Searches',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF141A28),
                        ),
                      ),
                      GestureDetector(
                        onTap: _clearAllRecent,
                        child: const Text(
                          'Clear All',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF94A3B8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 12,
                    children: _recentSearches
                        .map((label) => _buildSearchChip(context, label))
                        .toList(),
                  ),
                ),
                const SizedBox(height: 24),
              ],

              if (_matchingMentors.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    'Matching Mentors',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF141A28),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ..._matchingMentors.map((mentor) => _buildMentorCard(context, mentor)),
                const SizedBox(height: 16),
              ],

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  _query.isEmpty ? 'Suggested for You' : 'Matching Skills',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF141A28),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_suggestedSkills.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: Text(
                    'No matching skills found.',
                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                  ),
                )
              else
                ..._suggestedSkills.take(8).map(
                      (skill) => _buildSuggestedCard(context, skill),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchChip(BuildContext context, String label) {
    return GestureDetector(
      onTap: () {
        _searchController.text = label;
        _submitSearch(label);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF475569),
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              onTap: () => _removeRecent(label),
              child: const Icon(
                Icons.close,
                size: 14,
                color: Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMentorCard(BuildContext context, AppUser mentor) {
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
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: mentor.avatarColor.withValues(alpha: 0.2),
              child: Icon(Icons.person_rounded, color: mentor.avatarColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    mentor.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Color(0xFF141A28),
                    ),
                  ),
                  Text(
                    mentor.title,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }

  Widget _buildSuggestedCard(BuildContext context, SkillModel skill) {
    return GestureDetector(
      onTap: () {
        final uid = AppState.instance.currentUserId;
        if (uid > 0) {
          AppState.instance.skills.saveRecentSearch(uid, skill.title);
        }
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => UIDesignersScreen(skillCategory: skill.title),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFF1F5F9), width: 1.5),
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
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    skill.level.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: skill.tagTextColor,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    skill.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF141A28),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'with ${skill.requesterName ?? skill.categoryName}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                  ),
                ],
              ),
            ),
            Container(
              width: 72,
              height: 54,
              decoration: BoxDecoration(
                color: skill.tagBgColor,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(
                child: Icon(skill.icon, color: skill.tagTextColor, size: 28),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
