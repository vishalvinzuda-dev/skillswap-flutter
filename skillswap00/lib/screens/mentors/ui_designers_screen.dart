import 'package:flutter/material.dart';
import '../../common/widgets/illustrated_avatar.dart';
import '../../data/data.dart';
import 'expert_profile_screen.dart';

class UIDesignersScreen extends StatefulWidget {
  final String skillCategory;
  const UIDesignersScreen({super.key, this.skillCategory = 'UI Designers'});

  @override
  State<UIDesignersScreen> createState() => _UIDesignersScreenState();
}

class _UIDesignersScreenState extends State<UIDesignersScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = true;
  bool _showAllMentors = false;
  List<AppUser> _designers = [];

  @override
  void initState() {
    super.initState();
    AppState.instance.addListener(_onStateChanged);
    _loadDesigners();
  }

  @override
  void dispose() {
    AppState.instance.removeListener(_onStateChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) _loadDesigners();
  }

  Future<void> _loadDesigners() async {
    final uid = AppState.instance.currentUserId;
    try {
      final allMentors = await AppState.instance.users.getUsers(
        mentorsOnly: true,
        excludeUserId: uid > 0 ? uid : null,
      );
      if (mounted) {
        setState(() {
          _designers = allMentors;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  bool _matchesCategory(AppUser d) {
    final rawCat = widget.skillCategory.trim();
    if (rawCat.isEmpty || rawCat.toLowerCase() == 'ui designers') return true;
    final normalized = rawCat
        .replaceAll(RegExp(r'\s+Skills$', caseSensitive: false), '')
        .trim()
        .toLowerCase();
    return d.skillsOffer.any((s) => s.toLowerCase().contains(normalized)) ||
        d.title.toLowerCase().contains(normalized) ||
        d.bio.toLowerCase().contains(normalized);
  }

  @override
  Widget build(BuildContext context) {
    final categoryMatches = _designers.where(_matchesCategory).toList();
    final baseList = (_showAllMentors || categoryMatches.isEmpty)
        ? _designers
        : categoryMatches;
    final filtered = baseList.where((d) {
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        return d.name.toLowerCase().contains(q) ||
            d.title.toLowerCase().contains(q) ||
            d.skillsOffer.any((t) => t.toLowerCase().contains(q));
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFE2E8F0),
                          width: 1.2,
                        ),
                      ),
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 16,
                        color: Color(0xFF141A28),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      widget.skillCategory,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF141A28),
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  if (widget.skillCategory.toLowerCase() != 'ui designers' &&
                      categoryMatches.isNotEmpty)
                    TextButton(
                      onPressed: () =>
                          setState(() => _showAllMentors = !_showAllMentors),
                      child: Text(
                        _showAllMentors ? 'Matched Only' : 'All Mentors',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF7555F6),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFFE2E8F0),
                    width: 1.2,
                  ),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val.trim()),
                  decoration: const InputDecoration(
                    hintText: 'Search by name, role, or skill...',
                    hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 13.5),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: Color(0xFF94A3B8),
                      size: 20,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),

            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? const Center(
                          child: Text(
                            'No matching mentors found.',
                            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadDesigners,
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) => _buildDesignerCard(filtered[index]),
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesignerCard(AppUser designer) {
    final swapOnly = designer.goal == 'both';
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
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
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Stack(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFF1F5F9),
                      border: Border.all(color: const Color(0xFFEDE9FE), width: 2),
                    ),
                    child: ClipOval(
                      child: CustomPaint(
                        painter: IllustratedAvatarPainter(accentColor: designer.avatarColor),
                      ),
                    ),
                  ),
                  if (designer.isOnline)
                    Positioned(
                      right: 2,
                      bottom: 2,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      designer.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF141A28),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      designer.title.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF94A3B8),
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: swapOnly ? const Color(0xFFEEF2FF) : const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  swapOnly ? 'Swap only' : 'Swap or Mentoring',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: swapOnly ? const Color(0xFF4F46E5) : const Color(0xFFDC2626),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: designer.skillsOffer.map((tag) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Text(
                  tag,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ExpertProfileScreen(
                      user: designer,
                      userId: designer.id,
                      name: designer.name,
                      role: designer.title,
                      location: designer.location,
                      swapsCount: designer.swapsCount,
                      skillsCount: designer.skillsCount,
                      skillsOffer: designer.skillsOffer,
                      wantToLearn: designer.skillsLearn,
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF141927),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text(
                'View Profile',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
