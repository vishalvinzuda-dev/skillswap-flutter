import 'package:flutter/material.dart';
import '../../data/data.dart';
import 'my_requests_screen.dart';

class SkillOption {
  final String id;
  final String title;
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;

  const SkillOption({
    required this.id,
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
  });
}

class SendRequestScreen extends StatefulWidget {
  final int? recipientId;
  final String recipientName;
  final String offeringSkill;
  final String avatarUrl;

  const SendRequestScreen({
    super.key,
    this.recipientId,
    this.recipientName = 'Marcus Aurelius',
    this.offeringSkill = 'STOIC PHILOSOPHY',
    this.avatarUrl = '',
  });

  @override
  State<SendRequestScreen> createState() => _SendRequestScreenState();
}

class _SendRequestScreenState extends State<SendRequestScreen> {
  final TextEditingController _noteController = TextEditingController();
  late List<SkillOption> _skills;
  late String _selectedSkillId;
  int? _resolvedRecipientId;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _resolvedRecipientId = widget.recipientId;
    final userOffer = AppState.instance.currentUser?.skillsOffer ?? const [];
    if (userOffer.isNotEmpty) {
      final palette = [
        (Icons.code_rounded, const Color(0xFF4F46E5), const Color(0xFFEEF2FF)),
        (Icons.terminal_rounded, const Color(0xFF06B6D4), const Color(0xFFECFEFF)),
        (Icons.translate_rounded, const Color(0xFFEF4444), const Color(0xFFFEE2E2)),
        (Icons.palette_outlined, const Color(0xFF7555F6), const Color(0xFFF3E8FF)),
      ];
      _skills = List.generate(userOffer.length, (i) {
        final p = palette[i % palette.length];
        return SkillOption(
          id: 'skill_$i',
          title: userOffer[i],
          icon: p.$1,
          iconColor: p.$2,
          iconBgColor: p.$3,
        );
      });
    } else {
      _skills = const [
        SkillOption(
          id: 'ui_ux',
          title: 'UI/UX Design',
          icon: Icons.code_rounded,
          iconColor: Color(0xFF4F46E5),
          iconBgColor: Color(0xFFEEF2FF),
        ),
        SkillOption(
          id: 'python',
          title: 'Python Programming',
          icon: Icons.terminal_rounded,
          iconColor: Color(0xFF06B6D4),
          iconBgColor: Color(0xFFECFEFF),
        ),
        SkillOption(
          id: 'spanish',
          title: 'Spanish Conversation',
          icon: Icons.translate_rounded,
          iconColor: Color(0xFFEF4444),
          iconBgColor: Color(0xFFFEE2E2),
        ),
      ];
    }
    _selectedSkillId = _skills.first.id;
    if (userOffer.isEmpty) {
      _loadCatalogSkills();
    }
    if (_resolvedRecipientId == null) {
      _lookupRecipient();
    }
  }

  Future<void> _loadCatalogSkills() async {
    try {
      final catalog = await AppState.instance.skills.getSkills(approvalStatus: 'Approved');
      if (!mounted || catalog.isEmpty) return;
      final palette = [
        (Icons.code_rounded, const Color(0xFF4F46E5), const Color(0xFFEEF2FF)),
        (Icons.terminal_rounded, const Color(0xFF06B6D4), const Color(0xFFECFEFF)),
        (Icons.translate_rounded, const Color(0xFFEF4444), const Color(0xFFFEE2E2)),
        (Icons.palette_outlined, const Color(0xFF7555F6), const Color(0xFFF3E8FF)),
      ];
      setState(() {
        _skills = List.generate(catalog.take(6).length, (i) {
          final p = palette[i % palette.length];
          return SkillOption(
            id: 'cat_${catalog[i].id}',
            title: catalog[i].title,
            icon: p.$1,
            iconColor: p.$2,
            iconBgColor: p.$3,
          );
        });
        _selectedSkillId = _skills.first.id;
      });
    } catch (_) {}
  }

  Future<void> _lookupRecipient() async {
    try {
      final users = await AppState.instance.users.getUsers(query: widget.recipientName);
      if (mounted && users.isNotEmpty) {
        setState(() => _resolvedRecipientId = users.first.id);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _handleSendRequest() async {
    final senderId = AppState.instance.currentUserId;
    if (senderId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to send a swap request.')),
      );
      return;
    }

    int? recipientId = _resolvedRecipientId;
    if (recipientId == null) {
      final users = await AppState.instance.users.getUsers(query: widget.recipientName);
      if (users.isNotEmpty) recipientId = users.first.id;
    }

    if (recipientId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not resolve recipient user.')),
        );
      }
      return;
    }

    if (recipientId == senderId) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You cannot send a swap request to yourself.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return;
    }

    final selectedSkill = _skills.firstWhere((s) => s.id == _selectedSkillId);
    final note = _noteController.text.trim();

    setState(() => _isSending = true);
    try {
      await AppState.instance.swaps.createSwap(
        senderId: senderId,
        recipientId: recipientId,
        offeredSkill: selectedSkill.title,
        wantedSkill: widget.offeringSkill,
        personalNote: note.isNotEmpty
            ? note
            : 'Hi ${widget.recipientName.split(' ').first}, I would love to trade ${selectedSkill.title} for ${widget.offeringSkill}!',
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
                  'Swap request sent to ${widget.recipientName}!',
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildRecipientCard(),
                    const SizedBox(height: 28),
                    const Text(
                      'Select a skill to offer in return',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF141A28),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ..._skills.map((skill) => _buildSkillOptionTile(skill)),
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
                    _buildNoteInputBox(),
                    const SizedBox(height: 24),
                  ],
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
                    onTap: _isSending ? null : _handleSendRequest,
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

  Widget _buildRecipientCard() {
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
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFE2E8F0),
            ),
            child: Center(
              child: Text(
                widget.recipientName.isNotEmpty ? widget.recipientName[0].toUpperCase() : 'M',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF4F46E5),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.recipientName,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF141A28),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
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
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        widget.offeringSkill.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF4F46E5),
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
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
              child: Text(
                skill.title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF141A28),
                ),
              ),
            ),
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

  Widget _buildNoteInputBox() {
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
              "Hi ${widget.recipientName.split(' ').first}, I'd love to learn ${widget.offeringSkill.toLowerCase()} from you! I can help you with your projects in return.",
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
