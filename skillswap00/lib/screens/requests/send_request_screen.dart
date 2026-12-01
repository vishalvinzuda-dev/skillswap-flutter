import 'package:flutter/material.dart';
import '../../data/data.dart';
import 'my_requests_screen.dart';

class SkillOption {
  final String id;
  final String title;
  final String subtitle;
  final String? badgeLabel;
  final Color? badgeColor;
  final Color? badgeBgColor;
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;
  final bool fromUserProfile;
  final bool matchesMentor;

  const SkillOption({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.badgeLabel,
    this.badgeColor,
    this.badgeBgColor,
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
    this.fromUserProfile = false,
    this.matchesMentor = false,
  });
}

class SendRequestScreen extends StatefulWidget {
  final AppUser? recipientUser;
  final int? recipientId;
  final String? recipientName;
  final String? offeringSkill;
  final String avatarUrl;

  const SendRequestScreen({
    super.key,
    this.recipientUser,
    this.recipientId,
    this.recipientName,
    this.offeringSkill,
    this.avatarUrl = '',
  });

  @override
  State<SendRequestScreen> createState() => _SendRequestScreenState();
}

class _SendRequestScreenState extends State<SendRequestScreen> {
  final TextEditingController _noteController = TextEditingController();

  bool _isLoading = true;
  bool _isSending = false;

  bool _hasManuallySelectedRecipient = false;
  String? _pendingSelectedSkillTitle;

  AppUser? _currentUser;
  AppUser? _recipientUser;
  List<AppUser> _availableRecipients = [];
  List<SkillModel> _catalogSkills = [];
  List<SkillOption> _offerSkills = [];
  List<String> _recipientOfferingSkills = [];

  String? _selectedSkillId;
  String _selectedWantedSkill = '';

  static const _palette = [
    (Icons.code_rounded, Color(0xFF4F46E5), Color(0xFFEEF2FF)),
    (Icons.terminal_rounded, Color(0xFF06B6D4), Color(0xFFECFEFF)),
    (Icons.translate_rounded, Color(0xFFEF4444), Color(0xFFFEE2E2)),
    (Icons.palette_outlined, Color(0xFF7555F6), Color(0xFFF3E8FF)),
    (Icons.auto_awesome_rounded, Color(0xFFF59E0B), Color(0xFFFEF3C7)),
  ];

  @override
  void initState() {
    super.initState();
    _recipientUser = widget.recipientUser;
    AppState.instance.addListener(_onAppStateChanged);
    _loadFirebaseData();
  }

  @override
  void dispose() {
    AppState.instance.removeListener(_onAppStateChanged);
    _noteController.dispose();
    super.dispose();
  }

  void _onAppStateChanged() {
    if (mounted && !_isSending) {
      _loadFirebaseData(silent: true);
    }
  }

  Future<void> _loadFirebaseData({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() => _isLoading = true);
    }
    final uid = AppState.instance.currentUserId;
    try {
      final results = await Future.wait([
        if (uid > 0)
          AppState.instance.users
              .getUserById(uid)
              .then<AppUser?>((u) => u)
              .catchError((_) => AppState.instance.currentUser)
        else
          Future<AppUser?>.value(null),
        AppState.instance.users.getUsers(
          excludeUserId: uid > 0 ? uid : null,
          status: 'Active',
        ),
        AppState.instance.skills.getSkills(
          userId: uid > 0 ? uid : null,
          approvalStatus: 'Approved',
        ),
      ]);

      if (!mounted) return;

      final resolvedCurrentUser =
          (results[0] as AppUser?) ?? AppState.instance.currentUser;
      final allUsers = (results[1] as List<AppUser>)
          .where((u) => !u.isAdmin && u.id != uid)
          .toList();
      final approvedSkills = results[2] as List<SkillModel>;

      // Sort mentors with skillsOffer first so they are easy to pick.
      allUsers.sort((a, b) {
        final aScore = a.skillsOffer.isNotEmpty ? 1 : 0;
        final bScore = b.skillsOffer.isNotEmpty ? 1 : 0;
        if (aScore != bScore) return bScore.compareTo(aScore);
        return b.rating.compareTo(a.rating);
      });

      AppUser? resolvedRecipient = _resolveRecipient(allUsers);
      final targetId = _hasManuallySelectedRecipient
          ? _recipientUser?.id
          : (resolvedRecipient?.id ?? widget.recipientId);
      if (targetId != null && targetId > 0) {
        try {
          resolvedRecipient =
              await AppState.instance.users.getUserById(targetId);
        } catch (_) {}
      }

      final allowPassed = !_hasManuallySelectedRecipient &&
          (resolvedRecipient == null ||
              widget.recipientId == null ||
              resolvedRecipient.id == widget.recipientId);
      final recipientSkills = _extractRecipientSkills(
        resolvedRecipient,
        approvedSkills,
        allowPassedSkill: allowPassed,
      );
      final initialWanted = _pickInitialWantedSkill(recipientSkills);
      final offerOptions = _buildOfferOptions(
        resolvedCurrentUser,
        resolvedRecipient,
        approvedSkills,
      );

      if (!mounted) return;
      setState(() {
        _currentUser = resolvedCurrentUser;
        _availableRecipients = allUsers;
        _recipientUser = resolvedRecipient;
        _catalogSkills = approvedSkills;
        _recipientOfferingSkills = recipientSkills;
        if (_selectedWantedSkill.isEmpty ||
            !recipientSkills.contains(_selectedWantedSkill)) {
          _selectedWantedSkill = initialWanted;
        }
        _offerSkills = offerOptions;

        if (_pendingSelectedSkillTitle != null) {
          final pendingLower = _pendingSelectedSkillTitle!.toLowerCase();
          final matched = _offerSkills.where(
            (s) => s.title.toLowerCase() == pendingLower,
          );
          if (matched.isNotEmpty) {
            _selectedSkillId = matched.first.id;
            _pendingSelectedSkillTitle = null;
          }
        }

        if (_offerSkills.isEmpty) {
          _selectedSkillId = null;
        } else if (_selectedSkillId == null ||
            !_offerSkills.any((s) => s.id == _selectedSkillId)) {
          _selectedSkillId = _offerSkills.first.id;
        }
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  AppUser? _resolveRecipient(List<AppUser> users) {
    if (_hasManuallySelectedRecipient && _recipientUser != null) {
      final match = users.where((u) => u.id == _recipientUser!.id);
      if (match.isNotEmpty) return match.first;
      return _recipientUser;
    }
    if (_recipientUser != null && widget.recipientId == null) {
      final match = users.where((u) => u.id == _recipientUser!.id);
      if (match.isNotEmpty) return match.first;
    }
    if (widget.recipientId != null) {
      final byId = users.where((u) => u.id == widget.recipientId);
      if (byId.isNotEmpty) return byId.first;
    }
    final nameQuery = widget.recipientName?.trim().toLowerCase() ?? '';
    if (nameQuery.isNotEmpty) {
      final exact = users.where((u) => u.name.trim().toLowerCase() == nameQuery);
      if (exact.isNotEmpty) return exact.first;
      final partial = users.where((u) => u.name.toLowerCase().contains(nameQuery));
      if (partial.isNotEmpty) return partial.first;
    }
    return users.isNotEmpty ? users.first : widget.recipientUser;
  }

  List<String> _extractRecipientSkills(
    AppUser? recipient,
    List<SkillModel> catalog, {
    bool allowPassedSkill = true,
  }) {
    final list = <String>[];
    if (recipient != null) {
      for (final s in recipient.skillsOffer) {
        final trimmed = s.trim();
        if (trimmed.isNotEmpty && !list.contains(trimmed)) {
          list.add(trimmed);
        }
      }
    }
    final passed = widget.offeringSkill?.trim() ?? '';
    if (allowPassedSkill &&
        passed.isNotEmpty &&
        !list.any((s) => s.toLowerCase() == passed.toLowerCase())) {
      list.insert(0, passed);
    }
    if (list.isEmpty && catalog.isNotEmpty) {
      list.add(catalog.first.title);
    }
    return list;
  }

  String _pickInitialWantedSkill(List<String> recipientSkills) {
    final passed = widget.offeringSkill?.trim() ?? '';
    if (passed.isNotEmpty) {
      final matched = recipientSkills.where(
        (s) => s.toLowerCase() == passed.toLowerCase(),
      );
      if (matched.isNotEmpty) return matched.first;
    }
    return recipientSkills.isNotEmpty ? recipientSkills.first : '';
  }

  bool _skillsMatch(String a, String b) {
    final la = a.trim().toLowerCase();
    final lb = b.trim().toLowerCase();
    if (la.isEmpty || lb.isEmpty) return false;
    if (la == lb) return true;
    if (la.length >= 3 && lb.contains(la)) return true;
    if (lb.length >= 3 && la.contains(lb)) return true;
    return false;
  }

  String _optionIdFor(String title) {
    final slug = title
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return 'opt_${slug.isEmpty ? title.hashCode : slug}';
  }

  (IconData, Color, Color) _visualForSkill(
    String title,
    int index,
    List<SkillModel> catalog,
  ) {
    final lower = title.trim().toLowerCase();
    for (final skill in catalog) {
      if (_skillsMatch(skill.title, lower)) {
        return (
          DataVisualMapper.iconFromKey(skill.iconKey),
          skill.tagTextColor,
          skill.tagBgColor,
        );
      }
    }
    return _palette[index % _palette.length];
  }

  List<SkillOption> _buildOfferOptions(
    AppUser? currentUser,
    AppUser? recipient,
    List<SkillModel> catalog,
  ) {
    final userOffer = (currentUser?.skillsOffer ?? const <String>[])
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final mentorLearn = (recipient?.skillsLearn ?? const <String>[])
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final mentorOfferLower = (recipient?.skillsOffer ?? const <String>[])
        .map((s) => s.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toSet();
    final mentorFirst = (recipient?.name.trim().isNotEmpty == true)
        ? recipient!.name.trim().split(' ').first
        : 'Mentor';

    final seen = <String>{};
    final options = <SkillOption>[];

    // 1. Your Firebase profile skills that match what this mentor wants to learn.
    for (final title in userOffer) {
      final matchesMentor = mentorLearn.any((m) => _skillsMatch(title, m));
      if (!matchesMentor || !seen.add(title.toLowerCase())) continue;
      final vis = _visualForSkill(title, options.length, catalog);
      options.add(
        SkillOption(
          id: _optionIdFor(title),
          title: title,
          subtitle: "Matches $mentorFirst's learning goal • Your Firebase profile",
          badgeLabel: 'BEST MATCH',
          badgeColor: const Color(0xFF059669),
          badgeBgColor: const Color(0xFFD1FAE5),
          icon: vis.$1,
          iconColor: vis.$2,
          iconBgColor: vis.$3,
          fromUserProfile: true,
          matchesMentor: true,
        ),
      );
    }

    // 2. Skills the selected mentor explicitly wants to learn in Firebase.
    for (final title in mentorLearn) {
      final alreadyCoveredByMatch =
          userOffer.any((u) => _skillsMatch(u, title));
      if (alreadyCoveredByMatch || !seen.add(title.toLowerCase())) continue;
      final vis = _visualForSkill(title, options.length, catalog);
      options.add(
        SkillOption(
          id: _optionIdFor(title),
          title: title,
          subtitle: '$mentorFirst wants to learn • From Firebase',
          badgeLabel: 'MENTOR WANTS',
          badgeColor: const Color(0xFF4F46E5),
          badgeBgColor: const Color(0xFFEEF2FF),
          icon: vis.$1,
          iconColor: vis.$2,
          iconBgColor: vis.$3,
          fromUserProfile: false,
          matchesMentor: true,
        ),
      );
    }

    // 3. Remaining skills from your Firebase profile.
    for (final title in userOffer) {
      if (!seen.add(title.toLowerCase())) continue;
      final vis = _visualForSkill(title, options.length, catalog);
      final overlapWithMentorOffer =
          mentorOfferLower.contains(title.toLowerCase());
      options.add(
        SkillOption(
          id: _optionIdFor(title),
          title: title,
          subtitle: overlapWithMentorOffer
              ? 'From your Firebase profile • Also taught by $mentorFirst'
              : 'From your Firebase profile',
          icon: vis.$1,
          iconColor: vis.$2,
          iconBgColor: vis.$3,
          fromUserProfile: true,
          matchesMentor: false,
        ),
      );
    }

    // 4. Complementary approved Firebase catalog skills when mentor has no
    // explicit skills_learn or user has no profile skills yet.
    if (mentorLearn.isEmpty || options.isEmpty) {
      var addedFromCatalog = 0;
      final maxCatalogSuggestions = options.isEmpty ? catalog.length : 3;
      for (final skill in catalog) {
        if (addedFromCatalog >= maxCatalogSuggestions) break;
        final title = skill.title.trim();
        if (title.isEmpty) continue;
        final lower = title.toLowerCase();
        if (mentorOfferLower.contains(lower) || !seen.add(lower)) continue;
        final vis = _visualForSkill(title, options.length, catalog);
        options.add(
          SkillOption(
            id: _optionIdFor(title),
            title: title,
            subtitle: 'Suggested for $mentorFirst • Firebase catalog',
            badgeLabel: 'SUGGESTED',
            badgeColor: const Color(0xFF0284C7),
            badgeBgColor: const Color(0xFFE0F2FE),
            icon: vis.$1,
            iconColor: vis.$2,
            iconBgColor: vis.$3,
            fromUserProfile: false,
            matchesMentor: false,
          ),
        );
        addedFromCatalog++;
      }
    }

    return options;
  }

  Future<void> _selectRecipient(AppUser user) async {
    final skills = _extractRecipientSkills(
      user,
      _catalogSkills,
      allowPassedSkill: false,
    );
    final offerOptions = _buildOfferOptions(_currentUser, user, _catalogSkills);
    setState(() {
      _hasManuallySelectedRecipient = true;
      _recipientUser = user;
      _recipientOfferingSkills = skills;
      _selectedWantedSkill = skills.isNotEmpty ? skills.first : '';
      _offerSkills = offerOptions;
      _selectedSkillId = offerOptions.isNotEmpty ? offerOptions.first.id : null;
    });

    try {
      final freshRecipient = await AppState.instance.users.getUserById(user.id);
      if (!mounted || _recipientUser?.id != user.id) return;
      final freshSkills = _extractRecipientSkills(
        freshRecipient,
        _catalogSkills,
        allowPassedSkill: false,
      );
      final freshOffers = _buildOfferOptions(
        _currentUser,
        freshRecipient,
        _catalogSkills,
      );
      setState(() {
        _recipientUser = freshRecipient;
        _recipientOfferingSkills = freshSkills;
        if (!freshSkills.contains(_selectedWantedSkill)) {
          _selectedWantedSkill = freshSkills.isNotEmpty ? freshSkills.first : '';
        }
        _offerSkills = freshOffers;
        if (freshOffers.isEmpty) {
          _selectedSkillId = null;
        } else if (_selectedSkillId == null ||
            !freshOffers.any((s) => s.id == _selectedSkillId)) {
          _selectedSkillId = freshOffers.first.id;
        }
      });
    } catch (_) {}
  }

  Future<void> _showRecipientPickerSheet() async {
    if (_availableRecipients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No active mentors found in Firebase.')),
      );
      return;
    }
    final searchCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = _availableRecipients.where((u) {
            if (q.isEmpty) return true;
            return u.name.toLowerCase().contains(q) ||
                u.title.toLowerCase().contains(q) ||
                u.skillsOffer.any((s) => s.toLowerCase().contains(q)) ||
                u.skillsLearn.any((s) => s.toLowerCase().contains(q));
          }).toList();

          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.72,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Select Mentor from Firebase',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF141A28),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: searchCtrl,
                    onChanged: (_) => setModal(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search by name or skill...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'No matching mentors found.',
                              style: TextStyle(color: Color(0xFF94A3B8)),
                            ),
                          )
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final u = filtered[i];
                              final selected = _recipientUser?.id == u.id;
                              return ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(
                                    color: selected
                                        ? const Color(0xFF4F46E5)
                                        : const Color(0xFFF1F5F9),
                                  ),
                                ),
                                tileColor: selected ? const Color(0xFFF5F7FF) : Colors.white,
                                leading: CircleAvatar(
                                  backgroundColor: u.avatarColor.withValues(alpha: 0.16),
                                  child: Text(
                                    u.name.isNotEmpty ? u.name[0].toUpperCase() : 'M',
                                    style: TextStyle(
                                      color: u.avatarColor,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  u.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF141A28),
                                  ),
                                ),
                                subtitle: Text(
                                  [
                                    if (u.skillsOffer.isNotEmpty)
                                      'Offers: ${u.skillsOffer.join(', ')}'
                                    else
                                      u.title,
                                    if (u.skillsLearn.isNotEmpty)
                                      'Wants: ${u.skillsLearn.join(', ')}',
                                  ].join(' • '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                trailing: selected
                                    ? const Icon(Icons.check_circle_rounded, color: Color(0xFF4F46E5))
                                    : null,
                                onTap: () {
                                  _selectRecipient(u);
                                  Navigator.pop(ctx);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showAddOfferedSkillSheet() async {
    final uid = AppState.instance.currentUserId;
    final customCtrl = TextEditingController();
    final existingLower = _offerSkills.map((s) => s.title.toLowerCase()).toSet();
    final suggestions = _catalogSkills
        .where((s) => !existingLower.contains(s.title.trim().toLowerCase()))
        .toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Add a Skill to Offer',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF141A28),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Pick an approved Firebase skill or add your own skill to your profile.',
              style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
            ),
            if (suggestions.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: suggestions.take(8).map((skill) {
                  return ActionChip(
                    label: Text(skill.title),
                    backgroundColor: const Color(0xFFF5F7FF),
                    side: const BorderSide(color: Color(0xFFE0E7FF)),
                    labelStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF4F46E5),
                    ),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _addOfferedSkillToFirebase(skill.title, uid);
                    },
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: customCtrl,
                    decoration: InputDecoration(
                      hintText: 'Or type a skill (e.g. Figma)',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4F46E5),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () async {
                    final text = customCtrl.text.trim();
                    if (text.isEmpty) return;
                    Navigator.pop(ctx);
                    await _addOfferedSkillToFirebase(text, uid);
                  },
                  child: const Text('Add', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addOfferedSkillToFirebase(String skillTitle, int uid) async {
    final trimmed = skillTitle.trim();
    if (trimmed.isEmpty) return;
    _pendingSelectedSkillTitle = trimmed;
    try {
      if (uid > 0) {
        await AppState.instance.skills.addUserSkill(
          userId: uid,
          skillName: trimmed,
          relationType: 'offer',
        );
        await AppState.instance.refreshCurrentUser();
      }
      if (!mounted) return;
      final latestUser = AppState.instance.currentUser ?? _currentUser;
      final updatedUser = latestUser != null &&
              !latestUser.skillsOffer.any(
                (s) => s.trim().toLowerCase() == trimmed.toLowerCase(),
              )
          ? latestUser.copyWith(
              skillsOffer: [trimmed, ...latestUser.skillsOffer],
            )
          : latestUser;
      final rebuilt = _buildOfferOptions(
        updatedUser,
        _recipientUser,
        _catalogSkills,
      );
      setState(() {
        _currentUser = updatedUser;
        _offerSkills = rebuilt;
        final match = rebuilt.where(
          (s) => s.title.toLowerCase() == trimmed.toLowerCase(),
        );
        if (match.isNotEmpty) {
          _selectedSkillId = match.first.id;
        }
      });
    } catch (e) {
      _pendingSelectedSkillTitle = null;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save skill to Firebase: $e')),
        );
      }
    }
  }

  Future<void> _handleSendRequest() async {
    final senderId = AppState.instance.currentUserId;
    if (senderId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to send a swap request.')),
      );
      return;
    }

    final recipient = _recipientUser;
    final recipientId = recipient?.id ?? widget.recipientId;
    final recipientName = recipient?.name ?? widget.recipientName ?? '';

    if (recipientId == null || recipientId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a mentor from Firebase.')),
      );
      return;
    }

    if (recipientId == senderId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You cannot send a swap request to yourself.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (_offerSkills.isEmpty || _selectedSkillId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add or select a skill to offer in return.')),
      );
      return;
    }

    final selectedSkill = _offerSkills.firstWhere(
      (s) => s.id == _selectedSkillId,
      orElse: () => _offerSkills.first,
    );
    final wantedSkill = _selectedWantedSkill.trim().isNotEmpty
        ? _selectedWantedSkill.trim()
        : (widget.offeringSkill?.trim().isNotEmpty == true
            ? widget.offeringSkill!.trim()
            : 'Skill Mentorship');
    final note = _noteController.text.trim();

    setState(() => _isSending = true);
    try {
      await AppState.instance.swaps.createSwap(
        senderId: senderId,
        recipientId: recipientId,
        offeredSkill: selectedSkill.title,
        wantedSkill: wantedSkill,
        personalNote: note.isNotEmpty
            ? note
            : 'Hi ${recipientName.split(' ').first}, I would love to trade ${selectedSkill.title} for $wantedSkill!',
      );
      AppState.instance.notifyDataChanged();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Swap request sent to $recipientName!',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: const Duration(seconds: 2),
        ),
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const MyRequestsScreen(initialTabIndex: 1),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipientName =
        _recipientUser?.name ?? widget.recipientName ?? 'Select Mentor';

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(
                          color: const Color(0xFFF1F5F9),
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        color: Color(0xFF141A28),
                        size: 20,
                      ),
                    ),
                  ),
                  const Expanded(
                    child: Center(
                      child: Text(
                        'Send Swap Request',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF141A28),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
            ),

            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                      onRefresh: () => _loadFirebaseData(),
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildRecipientCard(recipientName),
                            const SizedBox(height: 28),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Select a skill to offer in return',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF141A28),
                                        ),
                                      ),
                                      if (_recipientUser != null) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          _recipientUser!.skillsLearn.isNotEmpty
                                              ? 'Adapted for ${_recipientUser!.name.split(' ').first} (wants: ${_recipientUser!.skillsLearn.join(', ')})'
                                              : 'Adapted for ${_recipientUser!.name.split(' ').first} from Firebase',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _showAddOfferedSkillSheet,
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: const Text(
                                    'Add Skill',
                                    style: TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFF4F46E5),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (_offerSkills.isEmpty)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Column(
                                  children: [
                                    const Text(
                                      'No offered skills found in your Firebase profile yet.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    TextButton(
                                      onPressed: _showAddOfferedSkillSheet,
                                      child: const Text('Add a Skill to Offer'),
                                    ),
                                  ],
                                ),
                              )
                            else
                              ..._offerSkills.map(_buildSkillOptionTile),
                            const SizedBox(height: 24),
                            const Text(
                              'Add a personal note (optional)',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF141A28),
                              ),
                            ),
                            const SizedBox(height: 12),
                            _buildNoteInputBox(recipientName),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: Container(
                width: double.infinity,
                height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFF4F46E5),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4F46E5).withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: (_isSending || _isLoading) ? null : _handleSendRequest,
                    child: Center(
                      child: _isSending
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Send Swap Request',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                SizedBox(width: 8),
                                Icon(Icons.send_rounded, color: Colors.white, size: 18),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecipientCard(String recipientName) {
    final avatarColor = _recipientUser?.avatarColor ?? const Color(0xFF4F46E5);
    final roleTitle = _recipientUser?.title ?? '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF1F5F9), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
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
                      color: avatarColor.withValues(alpha: 0.14),
                    ),
                    child: Center(
                      child: Text(
                        recipientName.isNotEmpty ? recipientName[0].toUpperCase() : 'M',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: avatarColor,
                        ),
                      ),
                    ),
                  ),
                  if (_recipientUser?.isOnline == true)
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
                      recipientName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF141A28),
                      ),
                    ),
                    if (roleTitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        roleTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              TextButton(
                onPressed: _showRecipientPickerSheet,
                child: const Text(
                  'Change',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4F46E5),
                  ),
                ),
              ),
            ],
          ),
          if (_recipientOfferingSkills.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                const Text(
                  'OFFERING',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF94A3B8),
                    letterSpacing: 0.6,
                  ),
                ),
                ..._recipientOfferingSkills.map((skill) {
                  final selected = _selectedWantedSkill == skill;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedWantedSkill = skill),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: selected ? const Color(0xFF4F46E5) : const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        skill.toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: selected ? Colors.white : const Color(0xFF4F46E5),
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ],
          if (_recipientUser != null && _recipientUser!.skillsLearn.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                const Text(
                  'LOOKING FOR',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF94A3B8),
                    letterSpacing: 0.6,
                  ),
                ),
                ..._recipientUser!.skillsLearn.map((skill) {
                  return GestureDetector(
                    onTap: () {
                      final matched = _offerSkills.where(
                        (o) => _skillsMatch(o.title, skill),
                      );
                      if (matched.isNotEmpty) {
                        setState(() => _selectedSkillId = matched.first.id);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        skill.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF059669),
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSkillOptionTile(SkillOption skill) {
    final isSelected = _selectedSkillId == skill.id;
    return GestureDetector(
      onTap: () => setState(() => _selectedSkillId = skill.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF5F7FF) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? const Color(0xFF4F46E5) : const Color(0xFFF1F5F9),
            width: isSelected ? 1.8 : 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: skill.iconBgColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(skill.icon, color: skill.iconColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          skill.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF141A28),
                          ),
                        ),
                      ),
                      if (skill.badgeLabel != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: skill.badgeBgColor ?? const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            skill.badgeLabel!,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: skill.badgeColor ?? const Color(0xFF4F46E5),
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (skill.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      skill.subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? const Color(0xFF4F46E5) : Colors.transparent,
                border: Border.all(
                  color: isSelected ? const Color(0xFF4F46E5) : const Color(0xFFCBD5E1),
                  width: 2,
                ),
              ),
              child: isSelected
                  ? const Center(
                      child: CircleAvatar(radius: 4, backgroundColor: Colors.white),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoteInputBox(String recipientName) {
    final firstName = recipientName.trim().isNotEmpty
        ? recipientName.trim().split(' ').first
        : 'there';
    final wanted = _selectedWantedSkill.isNotEmpty
        ? _selectedWantedSkill.toLowerCase()
        : 'this skill';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF1F5F9), width: 1.5),
      ),
      child: TextField(
        controller: _noteController,
        maxLines: 4,
        style: const TextStyle(
          fontSize: 14,
          color: Color(0xFF141A28),
          height: 1.5,
        ),
        decoration: InputDecoration(
          hintText:
              "Hi $firstName, I'd love to learn $wanted from you! I can help you with your projects in return.",
          hintStyle: const TextStyle(
            color: Color(0xFF94A3B8),
            fontSize: 14,
            height: 1.5,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(16),
        ),
      ),
    );
  }
}
