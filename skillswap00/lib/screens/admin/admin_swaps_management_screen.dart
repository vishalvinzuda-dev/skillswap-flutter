import 'package:flutter/material.dart';
import '../../data/data.dart';

/// Structured Admin CRUD screen for managing all user Swaps and Scheduled Sessions
class AdminSwapsManagementScreen extends StatefulWidget {
  final int initialTabIndex;
  const AdminSwapsManagementScreen({super.key, this.initialTabIndex = 0});

  @override
  State<AdminSwapsManagementScreen> createState() =>
      _AdminSwapsManagementScreenState();
}

class _AdminSwapsManagementScreenState extends State<AdminSwapsManagementScreen> {
  late int _tabIndex;
  bool _isLoading = true;
  List<SwapRequestModel> _swaps = [];
  List<SessionModel> _sessions = [];
  List<AppUser> _users = [];

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTabIndex;
    AppState.instance.addListener(_onStateChanged);
    _loadAll();
  }

  @override
  void dispose() {
    AppState.instance.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) _loadAll();
  }

  Future<void> _loadAll() async {
    try {
      final results = await Future.wait([
        AppState.instance.swaps.getSwaps(all: true),
        AppState.instance.sessions.getSessions(all: true),
        AppState.instance.users.getUsers(),
      ]);
      if (!mounted) return;
      setState(() {
        _swaps = results[0] as List<SwapRequestModel>;
        _sessions = results[1] as List<SessionModel>;
        _users = (results[2] as List<AppUser>).where((u) => !u.isAdmin).toList();
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showCreateSwapDialog() async {
    if (_users.length < 2) return;
    int senderId = _users.first.id;
    int recipientId = _users[1].id;
    final offerCtrl = TextEditingController();
    final wantCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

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
                const Text(
                  'Create Swap Request',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  initialValue: senderId,
                  decoration: InputDecoration(
                    labelText: 'Sender User',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: _users
                      .map((u) => DropdownMenuItem(value: u.id, child: Text(u.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModal(() => senderId = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: recipientId,
                  decoration: InputDecoration(
                    labelText: 'Recipient User',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: _users
                      .map((u) => DropdownMenuItem(value: u.id, child: Text(u.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModal(() => recipientId = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: offerCtrl,
                  decoration: InputDecoration(
                    labelText: 'Offered Skill',
                    hintText: 'e.g. UI Design',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: wantCtrl,
                  decoration: InputDecoration(
                    labelText: 'Wanted Skill',
                    hintText: 'e.g. Flutter & Dart',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  decoration: InputDecoration(
                    labelText: 'Note (Optional)',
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
                      if (offerCtrl.text.trim().isEmpty ||
                          wantCtrl.text.trim().isEmpty ||
                          senderId == recipientId) {
                        return;
                      }
                      Navigator.pop(ctx);
                      await AppState.instance.swaps.createSwap(
                        senderId: senderId,
                        recipientId: recipientId,
                        offeredSkill: offerCtrl.text.trim(),
                        wantedSkill: wantCtrl.text.trim(),
                        personalNote: noteCtrl.text.trim(),
                      );
                      AppState.instance.notifyDataChanged();
                      await _loadAll();
                    },
                    child: const Text('Create Swap', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showCreateSessionDialog() async {
    if (_users.length < 2) return;
    int hostId = _users.first.id;
    int guestId = _users[1].id;
    final titleCtrl = TextEditingController();
    final dateCtrl = TextEditingController(
      text: DateTime.now().add(const Duration(days: 2)).toIso8601String().split('T').first,
    );
    String platform = 'Jitsi Meet';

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
                const Text(
                  'Schedule Session (Admin)',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: titleCtrl,
                  decoration: InputDecoration(
                    labelText: 'Session Title',
                    hintText: 'e.g. Portfolio Review',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: hostId,
                  decoration: InputDecoration(
                    labelText: 'Host User',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: _users
                      .map((u) => DropdownMenuItem(value: u.id, child: Text(u.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModal(() => hostId = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: guestId,
                  decoration: InputDecoration(
                    labelText: 'Guest User',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: _users
                      .map((u) => DropdownMenuItem(value: u.id, child: Text(u.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModal(() => guestId = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: dateCtrl,
                  decoration: InputDecoration(
                    labelText: 'Date (YYYY-MM-DD)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: platform,
                  decoration: InputDecoration(
                    labelText: 'Platform',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: const ['Jitsi Meet', 'Zoom', 'Google Meet', 'In Person']
                      .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModal(() => platform = v);
                  },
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
                      if (titleCtrl.text.trim().isEmpty || hostId == guestId) return;
                      final dt = DateTime.tryParse(dateCtrl.text.trim()) ??
                          DateTime.now().add(const Duration(days: 2));
                      Navigator.pop(ctx);
                      await AppState.instance.sessions.createSession(
                        hostUserId: hostId,
                        guestUserId: guestId,
                        title: titleCtrl.text.trim(),
                        sessionDate: dt,
                        startTime: '10:00 AM',
                        timeRange: '10:00 AM - 11:30 AM',
                        durationMinutes: 90,
                        platform: platform,
                      );
                      AppState.instance.notifyDataChanged();
                      await _loadAll();
                    },
                    child: const Text('Create Session', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Swaps & Sessions CRUD',
          style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w800, fontSize: 18),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF7555F6),
        onPressed: _tabIndex == 0 ? _showCreateSwapDialog : _showCreateSessionDialog,
        child: const Icon(Icons.add_rounded, color: Colors.white),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
            child: Row(
              children: [
                Expanded(
                  child: _TabPill(
                    label: 'Swaps (${_swaps.length})',
                    selected: _tabIndex == 0,
                    onTap: () => setState(() => _tabIndex = 0),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _TabPill(
                    label: 'Sessions (${_sessions.length})',
                    selected: _tabIndex == 1,
                    onTap: () => setState(() => _tabIndex = 1),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadAll,
                    child: _tabIndex == 0 ? _buildSwapsList() : _buildSessionsList(),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSwapsList() {
    if (_swaps.isEmpty) {
      return const Center(child: Text('No swap requests found.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
      itemCount: _swaps.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final s = _swaps[i];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${s.senderName} → ${s.recipientName}',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                  ),
                  DropdownButton<String>(
                    value: const ['Pending', 'Accepted', 'Completed', 'Declined', 'Cancelled']
                            .contains(s.status)
                        ? s.status
                        : 'Pending',
                    underline: const SizedBox.shrink(),
                    items: const ['Pending', 'Accepted', 'Completed', 'Declined', 'Cancelled']
                        .map((st) => DropdownMenuItem(value: st, child: Text(st, style: const TextStyle(fontSize: 12))))
                        .toList(),
                    onChanged: (val) async {
                      if (val == null) return;
                      await AppState.instance.swaps.updateSwap(id: s.id, status: val);
                      AppState.instance.notifyDataChanged();
                      await _loadAll();
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20),
                    onPressed: () async {
                      await AppState.instance.swaps.deleteSwap(s.id);
                      AppState.instance.notifyDataChanged();
                      await _loadAll();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Offers: ${s.offeredSkill}  •  Wants: ${s.wantedSkill}',
                style: const TextStyle(fontSize: 13, color: Color(0xFF475569), fontWeight: FontWeight.w600),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSessionsList() {
    if (_sessions.isEmpty) {
      return const Center(child: Text('No sessions found.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
      itemCount: _sessions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final ses = _sessions[i];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      ses.title,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                  ),
                  DropdownButton<String>(
                    value: const ['Confirmed', 'Pending', 'Completed', 'Cancelled']
                            .contains(ses.status)
                        ? ses.status
                        : 'Confirmed',
                    underline: const SizedBox.shrink(),
                    items: const ['Confirmed', 'Pending', 'Completed', 'Cancelled']
                        .map((st) => DropdownMenuItem(value: st, child: Text(st, style: const TextStyle(fontSize: 12))))
                        .toList(),
                    onChanged: (val) async {
                      if (val == null) return;
                      await AppState.instance.sessions.updateSession(id: ses.id, status: val);
                      AppState.instance.notifyDataChanged();
                      await _loadAll();
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20),
                    onPressed: () async {
                      await AppState.instance.sessions.deleteSession(ses.id);
                      AppState.instance.notifyDataChanged();
                      await _loadAll();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${ses.hostName} & ${ses.guestName}  •  ${ses.dateMonthShort} ${ses.dateDayText} (${ses.startTime})  •  ${ses.platform}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TabPill({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF7555F6) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: selected ? Colors.white : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }
}
