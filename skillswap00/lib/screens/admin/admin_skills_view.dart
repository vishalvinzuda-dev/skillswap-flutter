import 'package:flutter/material.dart';
import '../../data/data.dart';
import 'admin_widgets.dart';

class SkillRequestData {
  final int skillId;
  final int categoryId;
  final String id;
  final String categoryTag;
  final Color tagBgColor;
  final Color tagTextColor;
  final String title;
  final String shortDescription;
  final String fullDescription;
  final String requesterName;
  final String timeAgo;
  final String category;
  final String level;
  final String sessions;
  String status;

  SkillRequestData({
    required this.skillId,
    required this.categoryId,
    required this.id,
    required this.categoryTag,
    required this.tagBgColor,
    required this.tagTextColor,
    required this.title,
    required this.shortDescription,
    required this.fullDescription,
    required this.requesterName,
    required this.timeAgo,
    required this.category,
    required this.level,
    required this.sessions,
    required this.status,
  });

  factory SkillRequestData.fromSkill(SkillModel s) {
    final desc = s.description;
    return SkillRequestData(
      skillId: s.id,
      categoryId: s.categoryId,
      id: '${s.id}',
      categoryTag: s.tagLabel,
      tagBgColor: s.tagBgColor,
      tagTextColor: s.tagTextColor,
      title: s.title,
      shortDescription: desc.length > 75 ? '${desc.substring(0, 75)}...' : desc,
      fullDescription: desc,
      requesterName: s.requesterName ?? 'Community Member',
      timeAgo: s.timeAgo,
      category: s.categoryName,
      level: s.level,
      sessions: s.sessionsFormat,
      status: s.approvalStatus,
    );
  }
}

class AdminSkillsView extends StatefulWidget {
  final VoidCallback? onAvatarTap;

  const AdminSkillsView({super.key, this.onAvatarTap});

  @override
  State<AdminSkillsView> createState() => _AdminSkillsViewState();
}

class _AdminSkillsViewState extends State<AdminSkillsView> {
  String _selectedTab = 'Pending';
  bool _isLoading = true;
  String? _errorMessage;
  List<SkillRequestData> _requests = [];
  List<CategoryModel> _categories = [];

  @override
  void initState() {
    super.initState();
    AppState.instance.addListener(_onStateChanged);
    _loadSkills();
  }

  @override
  void dispose() {
    AppState.instance.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) _loadSkills();
  }

  Future<void> _loadSkills() async {
    try {
      final results = await Future.wait([
        AppState.instance.skills.getSkills(),
        AppState.instance.categories.getCategories(),
      ]);
      if (!mounted) return;
      final skills = results[0] as List<SkillModel>;
      final cats = results[1] as List<CategoryModel>;
      setState(() {
        _requests = skills.map(SkillRequestData.fromSkill).toList();
        _categories = cats;
        _errorMessage = null;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _showSkillFormSheet({SkillRequestData? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.fullDescription ?? '');
    final formatCtrl = TextEditingController(
      text: existing?.sessions ?? '3 Sessions • 1 hr each',
    );
    int categoryId = existing?.categoryId ?? (_categories.isNotEmpty ? _categories.first.id : 1);
    String level = existing?.level ?? 'Intermediate';
    if (!['Beginner', 'Intermediate', 'Advanced', 'All Levels'].contains(level)) {
      level = 'Intermediate';
    }
    String status = existing?.status ?? 'Approved';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            20,
            24,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null ? 'Create Skill' : 'Edit Skill',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: titleCtrl,
                  decoration: InputDecoration(
                    labelText: 'Skill Title',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                if (_categories.isNotEmpty)
                  DropdownButtonFormField<int>(
                    initialValue: _categories.any((c) => c.id == categoryId)
                        ? categoryId
                        : _categories.first.id,
                    decoration: InputDecoration(
                      labelText: 'Category',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: _categories
                        .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModal(() => categoryId = v);
                    },
                  ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: level,
                  decoration: InputDecoration(
                    labelText: 'Level',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: const ['Beginner', 'Intermediate', 'Advanced', 'All Levels']
                      .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModal(() => level = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: formatCtrl,
                  decoration: InputDecoration(
                    labelText: 'Sessions Format',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7555F6),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () async {
                      final title = titleCtrl.text.trim();
                      if (title.isEmpty) return;
                      Navigator.pop(ctx);
                      if (existing == null) {
                        final catName = _categories
                            .firstWhere(
                              (c) => c.id == categoryId,
                              orElse: () => _categories.first,
                            )
                            .name;
                        await AppState.instance.skills.createSkill(
                          categoryId: categoryId,
                          title: title,
                          description: descCtrl.text.trim(),
                          level: level,
                          sessionsFormat: formatCtrl.text.trim(),
                          tagLabel: catName.toUpperCase(),
                          requestedByUserId: AppState.instance.currentUserId > 0
                              ? AppState.instance.currentUserId
                              : 1,
                          approvalStatus: status,
                        );
                      } else {
                        await AppState.instance.skills.updateSkill(
                          id: existing.skillId,
                          categoryId: categoryId,
                          title: title,
                          description: descCtrl.text.trim(),
                          level: level,
                          sessionsFormat: formatCtrl.text.trim(),
                        );
                      }
                      AppState.instance.notifyDataChanged();
                      await _loadSkills();
                    },
                    child: Text(
                      existing == null ? 'Create Skill' : 'Save Changes',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteSkill(SkillRequestData item) async {
    await AppState.instance.skills.deleteSkill(item.skillId);
    AppState.instance.notifyDataChanged();
    await _loadSkills();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Deleted skill '${item.title}'")),
      );
    }
  }

  Future<void> _approveRequest(SkillRequestData item) async {
    final previousStatus = item.status;
    await AppState.instance.skills.updateSkill(id: item.skillId, approvalStatus: 'Approved');
    AppState.instance.notifyDataChanged();
    await _loadSkills();
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Skill '${item.title}' approved successfully!"),
        backgroundColor: const Color(0xFF14B8A6),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        action: SnackBarAction(
          label: 'UNDO',
          textColor: Colors.white,
          onPressed: () async {
            await AppState.instance.skills.updateSkill(id: item.skillId, approvalStatus: previousStatus);
            AppState.instance.notifyDataChanged();
            await _loadSkills();
          },
        ),
      ),
    );
  }

  Future<void> _rejectRequest(SkillRequestData item) async {
    final previousStatus = item.status;
    await AppState.instance.skills.updateSkill(id: item.skillId, approvalStatus: 'Rejected');
    AppState.instance.notifyDataChanged();
    await _loadSkills();
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Skill '${item.title}' rejected."),
        backgroundColor: const Color(0xFFEF4444),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        action: SnackBarAction(
          label: 'UNDO',
          textColor: Colors.white,
          onPressed: () async {
            await AppState.instance.skills.updateSkill(id: item.skillId, approvalStatus: previousStatus);
            AppState.instance.notifyDataChanged();
            await _loadSkills();
          },
        ),
      ),
    );
  }

  Future<void> _restoreToPending(SkillRequestData item) async {
    await AppState.instance.skills.updateSkill(id: item.skillId, approvalStatus: 'Pending');
    AppState.instance.notifyDataChanged();
    await _loadSkills();
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Skill '${item.title}' moved back to Pending."),
        backgroundColor: const Color(0xFF6366F1),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _showRequestDetailsModal(SkillRequestData item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 14,
            bottom: MediaQuery.of(ctx).padding.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 44,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Badge & Status row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: item.tagBgColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      item.categoryTag,
                      style: TextStyle(
                        color: item.tagTextColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: item.status == 'Approved'
                          ? const Color(0xFFDCFCE7)
                          : item.status == 'Rejected'
                              ? const Color(0xFFFFE4E6)
                              : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      item.status,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: item.status == 'Approved'
                            ? const Color(0xFF16A34A)
                            : item.status == 'Rejected'
                                ? const Color(0xFFE11D48)
                                : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Title
              Text(
                item.title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 14),

              // Requester row
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFF3B82F6),
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Requested by ${item.requesterName}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        item.timeAgo,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Description
              const Text(
                'Full Proposal Details',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                item.fullDescription,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 16),

              // Extra specs
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFF1F5F9)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildSpecItem('Category', item.category),
                    _buildSpecDivider(),
                    _buildSpecItem('Level', item.level),
                    _buildSpecDivider(),
                    _buildSpecItem('Sessions', item.sessions.split('•').first.trim()),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Action buttons inside sheet
              if (item.status == 'Pending') ...[
                Row(
                  children: [
                    Expanded(
                      child: Material(
                        color: const Color(0xFF17C2D8),
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          onTap: () {
                            Navigator.pop(ctx);
                            _approveRequest(item);
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: const SizedBox(
                            height: 48,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.check_rounded, color: Colors.white, size: 20),
                                SizedBox(width: 8),
                                Text(
                                  'Approve',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Material(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          onTap: () {
                            Navigator.pop(ctx);
                            _rejectRequest(item);
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: const SizedBox(
                            height: 48,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.close_rounded, color: Color(0xFF475569), size: 20),
                                SizedBox(width: 8),
                                Text(
                                  'Reject',
                                  style: TextStyle(
                                    color: Color(0xFF475569),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _restoreToPending(item);
                    },
                    icon: const Icon(Icons.undo_rounded, size: 18),
                    label: const Text('Move Back to Pending'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF6C5CE7),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showSkillFormSheet(existing: item);
                      },
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit Skill'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _deleteSkill(item);
                      },
                      icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFEF4444)),
                      label: const Text('Delete', style: TextStyle(color: Color(0xFFEF4444))),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFFECACA)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSpecItem(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF94A3B8),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12.5,
            color: Color(0xFF0F172A),
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildSpecDivider() {
    return Container(
      width: 1,
      height: 28,
      color: const Color(0xFFE2E8F0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredRequests =
        _requests.where((r) => r.status == _selectedTab).toList();

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Admin Top Bar matching master page design
          AdminTopBar(onAvatarTap: widget.onAvatarTap),

          // Title: "Skill Requests" + Add Skill Button
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Skill Requests',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton.icon(
                  onPressed: () => _showSkillFormSheet(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7555F6),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),

          // Tabs: Pending / Approved / Rejected
          _buildTabBar(),

          // Divider below tabs
          const Divider(
            height: 1,
            thickness: 1,
            color: Color(0xFFF1F5F9),
          ),

          // List of Cards
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_errorMessage!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFEF4444))),
                              const SizedBox(height: 12),
                              ElevatedButton(onPressed: _loadSkills, child: const Text('Retry')),
                            ],
                          ),
                        ),
                      )
                    : filteredRequests.isEmpty
                    ? _buildEmptyState()
                    : RefreshIndicator(
                        onRefresh: _loadSkills,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
                          itemCount: filteredRequests.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 16),
                          itemBuilder: (context, index) {
                            return _buildRequestCard(filteredRequests[index]);
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          Expanded(child: _buildTabItem('Pending')),
          Expanded(child: _buildTabItem('Approved')),
          Expanded(child: _buildTabItem('Rejected')),
        ],
      ),
    );
  }

  Widget _buildTabItem(String tabName) {
    final isSelected = _selectedTab == tabName;
    final activeColor = const Color(0xFF6C5CE7);
    final inactiveColor = const Color(0xFF8E9BAE);

    return InkWell(
      onTap: () => setState(() => _selectedTab = tabName),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tabName,
              style: TextStyle(
                fontSize: 16,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected ? activeColor : inactiveColor,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: 3.5,
              width: 58,
              decoration: BoxDecoration(
                color: isSelected ? activeColor : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRequestCard(SkillRequestData item) {
    final isPending = item.status == 'Pending';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: const Color(0xFFF1F5F9),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.035),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Category Tag on left, Circle Chevron on right
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: item.tagBgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  item.categoryTag,
                  style: TextStyle(
                    color: item.tagTextColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              InkWell(
                onTap: () => _showRequestDetailsModal(item),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFFF8FAFC),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: Color(0xFFCBD5E1),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Skill Title
          Text(
            item.title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
              letterSpacing: -0.3,
            ),
          ),

          const SizedBox(height: 6),

          // Short Description
          Text(
            item.shortDescription,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w400,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),

          const SizedBox(height: 14),

          // Requester Info Row
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF3B82F6),
                ),
                child: const Center(
                  child: Icon(
                    Icons.person_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Requested by ${item.requesterName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      item.timeAgo,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Action Buttons Row
          if (isPending) ...[
            Row(
              children: [
                // Approve Button (Cyan)
                Expanded(
                  child: Material(
                    color: const Color(0xFF17C2D8),
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      onTap: () => _approveRequest(item),
                      borderRadius: BorderRadius.circular(16),
                      child: const SizedBox(
                        height: 46,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 19,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Approve',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Reject Button (Light Grey)
                Expanded(
                  child: Material(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      onTap: () => _rejectRequest(item),
                      borderRadius: BorderRadius.circular(16),
                      child: const SizedBox(
                        height: 46,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.close_rounded,
                              color: Color(0xFF475569),
                              size: 19,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Reject',
                              style: TextStyle(
                                color: Color(0xFF475569),
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ] else if (item.status == 'Approved') ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: Color(0xFF16A34A),
                        size: 16,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Approved',
                        style: TextStyle(
                          color: Color(0xFF16A34A),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _restoreToPending(item),
                  icon: const Icon(Icons.undo_rounded, size: 16),
                  label: const Text('Move to Pending'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE4E6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.cancel_rounded,
                        color: Color(0xFFE11D48),
                        size: 16,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Rejected',
                        style: TextStyle(
                          color: Color(0xFFE11D48),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _restoreToPending(item),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Restore Request'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF6C5CE7),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_outline_rounded,
                size: 40,
                color: Color(0xFF94A3B8),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No $_selectedTab Requests',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'There are no skill requests in the $_selectedTab queue.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
