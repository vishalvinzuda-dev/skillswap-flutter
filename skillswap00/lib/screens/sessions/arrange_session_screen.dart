import 'package:flutter/material.dart';
import '../../data/data.dart';
import 'session_details_screen.dart';

/// Screen for arranging a new skill swap session or rescheduling an existing
/// session, connected directly to Firebase RTDB via [AppState.instance].
class ArrangeSessionScreen extends StatefulWidget {
  final SwapRequestModel? swapRequest;
  final SessionModel? existingSession;
  final AppUser? initialPartner;
  final DateTime? initialDate;
  final bool navigateToDetailsOnSave;

  const ArrangeSessionScreen({
    super.key,
    this.swapRequest,
    this.existingSession,
    this.initialPartner,
    this.initialDate,
    this.navigateToDetailsOnSave = true,
  });

  @override
  State<ArrangeSessionScreen> createState() => _ArrangeSessionScreenState();
}

class _ArrangeSessionScreenState extends State<ArrangeSessionScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;

  late DateTime _selectedDate;
  TimeOfDay _selectedTime = const TimeOfDay(hour: 10, minute: 0);
  int _durationMinutes = 60;
  String _selectedPlatform = 'Jitsi Meet';

  AppUser? _selectedPartner;
  SwapRequestModel? _selectedSwap;
  List<AppUser> _availablePartners = [];
  List<SwapRequestModel> _acceptedSwaps = [];
  List<SessionModel> _existingSessions = [];

  static const List<TimeOfDay> _quickSlots = [
    TimeOfDay(hour: 9, minute: 30),
    TimeOfDay(hour: 11, minute: 0),
    TimeOfDay(hour: 14, minute: 0),
    TimeOfDay(hour: 16, minute: 30),
    TimeOfDay(hour: 19, minute: 0),
  ];

  static const List<int> _durations = [30, 45, 60, 90];
  static const String _defaultPlatform = 'Jitsi Meet';

  static const List<String> _weekdaysShort = [
    'MON',
    'TUE',
    'WED',
    'THU',
    'FRI',
    'SAT',
    'SUN',
  ];

  static const List<String> _monthsShort = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];

  bool get _isRescheduling => widget.existingSession != null;

  @override
  void initState() {
    super.initState();
    _selectedSwap = widget.swapRequest;
    _selectedPartner = widget.initialPartner;

    final existing = widget.existingSession;
    if (existing != null) {
      _selectedDate = DateTime(
        existing.sessionDate.year,
        existing.sessionDate.month,
        existing.sessionDate.day,
      );
      _selectedTime = _parseTimeOfDay(existing.startTime) ?? _selectedTime;
      _durationMinutes = _durations.contains(existing.durationMinutes)
          ? existing.durationMinutes
          : 60;
      _selectedPlatform = existing.platform.trim().isNotEmpty
          ? existing.platform
          : _defaultPlatform;
      _titleController.text = existing.title;
      _notesController.text = existing.notes;
    } else {
      final baseDate = widget.initialDate ?? DateTime.now().add(const Duration(days: 1));
      _selectedDate = DateTime(baseDate.year, baseDate.month, baseDate.day);
      if (_selectedSwap != null) {
        _titleController.text =
            '${_selectedSwap!.offeredSkill} & ${_selectedSwap!.wantedSkill} Swap';
        if (_selectedSwap!.personalNote.trim().isNotEmpty) {
          _notesController.text = _selectedSwap!.personalNote.trim();
        }
      } else if (widget.initialPartner != null &&
          widget.initialPartner!.skillsOffer.isNotEmpty) {
        _titleController.text =
            '${widget.initialPartner!.skillsOffer.first} Session';
      }
    }

    _loadFirebaseData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadFirebaseData() async {
    final uid = AppState.instance.currentUserId;
    try {
      final results = await Future.wait([
        AppState.instance.users.getUsers(
          excludeUserId: uid > 0 ? uid : null,
          status: 'Active',
        ),
        if (uid > 0)
          AppState.instance.swaps.getSwaps(userId: uid, status: 'Accepted')
        else
          Future<List<SwapRequestModel>>.value(const []),
        if (uid > 0)
          AppState.instance.sessions.getSessions(userId: uid)
        else
          Future<List<SessionModel>>.value(const []),
      ]);

      if (!mounted) return;

      final users = (results[0] as List<AppUser>)
          .where((u) => !u.isAdmin && u.id != uid)
          .toList()
        ..sort((a, b) => b.rating.compareTo(a.rating));
      final acceptedSwaps = results[1] as List<SwapRequestModel>;
      final sessions = (results[2] as List<SessionModel>)
          .where((s) => s.status != 'Cancelled')
          .toList();

      final linkedSwapIds = sessions
          .map((s) => s.swapRequestId)
          .whereType<int>()
          .toSet();
      final unscheduledSwaps = acceptedSwaps
          .where((sw) => !linkedSwapIds.contains(sw.id))
          .toList();

      AppUser? resolvedPartner = _selectedPartner;
      int? targetPartnerId;
      if (widget.existingSession != null && uid > 0) {
        targetPartnerId = widget.existingSession!.hostUserId == uid
            ? widget.existingSession!.guestUserId
            : widget.existingSession!.hostUserId;
      } else if (_selectedSwap != null && uid > 0) {
        targetPartnerId = _selectedSwap!.senderId == uid
            ? _selectedSwap!.recipientId
            : _selectedSwap!.senderId;
      }

      if (targetPartnerId != null && targetPartnerId > 0) {
        final match = users.where((u) => u.id == targetPartnerId);
        if (match.isNotEmpty) {
          resolvedPartner = match.first;
        } else {
          try {
            resolvedPartner =
                await AppState.instance.users.getUserById(targetPartnerId);
          } catch (_) {}
        }
      } else if (resolvedPartner == null) {
        if (unscheduledSwaps.isNotEmpty && uid > 0) {
          final firstSwap = unscheduledSwaps.first;
          _selectedSwap = firstSwap;
          final pid = firstSwap.senderId == uid
              ? firstSwap.recipientId
              : firstSwap.senderId;
          final match = users.where((u) => u.id == pid);
          if (match.isNotEmpty) resolvedPartner = match.first;
        }
        resolvedPartner ??= users.isNotEmpty ? users.first : null;
      }

      if (!mounted) return;
      setState(() {
        _availablePartners = users;
        _acceptedSwaps = unscheduledSwaps;
        _existingSessions = sessions;
        _selectedPartner = resolvedPartner;
        if (_titleController.text.trim().isEmpty) {
          _titleController.text = _defaultTitleFor(resolvedPartner, _selectedSwap);
        }
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _defaultTitleFor(AppUser? partner, SwapRequestModel? swap) {
    if (swap != null) {
      return '${swap.offeredSkill} & ${swap.wantedSkill} Swap';
    }
    if (partner != null && partner.skillsOffer.isNotEmpty) {
      return '${partner.skillsOffer.first} Mentorship';
    }
    return 'Skill Swap Session';
  }

  TimeOfDay? _parseTimeOfDay(String raw) {
    final trimmed = raw.trim().toUpperCase();
    final match = RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)?$').firstMatch(trimmed);
    if (match == null) return null;
    var hour = int.tryParse(match.group(1)!) ?? 10;
    final minute = int.tryParse(match.group(2)!) ?? 0;
    final period = match.group(3);
    if (period == 'PM' && hour < 12) hour += 12;
    if (period == 'AM' && hour == 12) hour = 0;
    return TimeOfDay(hour: hour.clamp(0, 23), minute: minute.clamp(0, 59));
  }

  String _formatTimeOfDay(TimeOfDay t) {
    final hour12 = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final hh = hour12.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hh:$mm $period';
  }

  String _buildTimeRange(TimeOfDay start, int durationMins) {
    final totalStart = start.hour * 60 + start.minute;
    final totalEnd = (totalStart + durationMins) % (24 * 60);
    final end = TimeOfDay(hour: totalEnd ~/ 60, minute: totalEnd % 60);
    return '${_formatTimeOfDay(start)} - ${_formatTimeOfDay(end)}';
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _hasSessionOn(DateTime date) =>
      _existingSessions.any((s) => _isSameDay(s.sessionDate, date));

  List<DateTime> get _dateStrip {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    final strip = List.generate(7, (i) => start.add(Duration(days: i)));
    if (!strip.any((d) => _isSameDay(d, _selectedDate))) {
      return [_selectedDate, ...strip.take(6)];
    }
    return strip;
  }

  Future<void> _pickCalendarDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = _selectedDate.isBefore(today) ? today : _selectedDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: DateTime(now.year + 2, 12, 31),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF7555F6),
              onPrimary: Colors.white,
              onSurface: Color(0xFF141A28),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _pickCustomTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF7555F6),
              onPrimary: Colors.white,
              onSurface: Color(0xFF141A28),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _showPartnerPickerSheet() async {
    if (_availablePartners.isEmpty && _acceptedSwaps.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No active mentors found in Firebase.')),
      );
      return;
    }
    final uid = AppState.instance.currentUserId;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SizedBox(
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
                'Arrange With Mentor / Swap',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF141A28),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  children: [
                    if (_acceptedSwaps.isNotEmpty) ...[
                      const Text(
                        'ACCEPTED SWAPS READY TO SCHEDULE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF94A3B8),
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ..._acceptedSwaps.map((sw) {
                        final partnerId =
                            sw.senderId == uid ? sw.recipientId : sw.senderId;
                        final partnerName =
                            sw.senderId == uid ? sw.recipientName : sw.senderName;
                        final isSelected = _selectedSwap?.id == sw.id;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: isSelected
                                    ? const Color(0xFF7555F6)
                                    : const Color(0xFFE2E8F0),
                              ),
                            ),
                            tileColor: isSelected
                                ? const Color(0xFFF5F3FF)
                                : Colors.white,
                            leading: CircleAvatar(
                              backgroundColor:
                                  const Color(0xFF10B981).withValues(alpha: 0.14),
                              child: Text(
                                partnerName.isNotEmpty
                                    ? partnerName[0].toUpperCase()
                                    : 'S',
                                style: const TextStyle(
                                  color: Color(0xFF10B981),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            title: Text(
                              partnerName,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${sw.offeredSkill} ↔ ${sw.wantedSkill}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: isSelected
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: Color(0xFF7555F6),
                                  )
                                : null,
                            onTap: () {
                              final matchedPartner = _availablePartners
                                  .where((u) => u.id == partnerId)
                                  .firstOrNull;
                              setState(() {
                                _selectedSwap = sw;
                                _selectedPartner = matchedPartner;
                                _titleController.text =
                                    '${sw.offeredSkill} & ${sw.wantedSkill} Swap';
                              });
                              Navigator.pop(ctx);
                            },
                          ),
                        );
                      }),
                      const SizedBox(height: 14),
                    ],
                    const Text(
                      'ALL FIREBASE MENTORS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF94A3B8),
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._availablePartners.map((u) {
                      final isSelected =
                          _selectedSwap == null && _selectedPartner?.id == u.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: isSelected
                                  ? const Color(0xFF7555F6)
                                  : const Color(0xFFF1F5F9),
                            ),
                          ),
                          tileColor: isSelected
                              ? const Color(0xFFF5F3FF)
                              : Colors.white,
                          leading: CircleAvatar(
                            backgroundColor:
                                u.avatarColor.withValues(alpha: 0.16),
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
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            u.skillsOffer.isNotEmpty
                                ? u.skillsOffer.join(', ')
                                : u.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: isSelected
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: Color(0xFF7555F6),
                                )
                              : null,
                          onTap: () {
                            setState(() {
                              _selectedSwap = null;
                              _selectedPartner = u;
                              _titleController.text = _defaultTitleFor(u, null);
                            });
                            Navigator.pop(ctx);
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveSession() async {
    final uid = AppState.instance.currentUserId;
    if (uid <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to schedule a session.')),
      );
      return;
    }

    final title = _titleController.text.trim().isNotEmpty
        ? _titleController.text.trim()
        : _defaultTitleFor(_selectedPartner, _selectedSwap);
    final startTime = _formatTimeOfDay(_selectedTime);
    final timeRange = _buildTimeRange(_selectedTime, _durationMinutes);
    final notes = _notesController.text.trim();

    int guestId = _selectedPartner?.id ?? 0;
    if (guestId <= 0 && _selectedSwap != null) {
      guestId = _selectedSwap!.senderId == uid
          ? _selectedSwap!.recipientId
          : _selectedSwap!.senderId;
    }
    if (!_isRescheduling && guestId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a mentor or swap partner.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      SessionModel saved;
      if (_isRescheduling) {
        saved = await AppState.instance.sessions.updateSession(
          id: widget.existingSession!.id,
          title: title,
          sessionDate: _selectedDate,
          startTime: startTime,
          timeRange: timeRange,
          durationMinutes: _durationMinutes,
          platform: _selectedPlatform,
          notes: notes,
        );
      } else {
        saved = await AppState.instance.sessions.createSession(
          swapRequestId: _selectedSwap?.id,
          hostUserId: uid,
          guestUserId: guestId,
          title: title,
          sessionDate: _selectedDate,
          startTime: startTime,
          timeRange: timeRange,
          durationMinutes: _durationMinutes,
          platform: _selectedPlatform,
          notes: notes,
        );
      }
      AppState.instance.notifyDataChanged();

      if (!mounted) return;
      final dateLabel =
          '${_selectedDate.day} ${_monthsShort[_selectedDate.month - 1]}';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _isRescheduling
                      ? 'Session updated for $dateLabel at $startTime!'
                      : 'Session arranged for $dateLabel at $startTime!',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );

      if (widget.navigateToDetailsOnSave) {
        final partnerName = saved.participantNameFor(uid);
        final partnerRole = saved.participantRoleFor(uid);
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => SessionDetailsScreen(
              session: saved,
              sessionId: saved.id,
              title: saved.title,
              status: saved.status,
              dateMonth: saved.dateMonthShort,
              dateDay: saved.dateDayText,
              dateYearText: saved.dateYearText,
              timeRange: saved.timeRange,
              durationText: saved.durationText,
              participantName: partnerName,
              participantRole: partnerRole,
            ),
          ),
        );
      } else {
        Navigator.pop(context, saved);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = AppState.instance.currentUserId;
    final partnerName = _selectedPartner?.name ??
        (_selectedSwap != null
            ? (_selectedSwap!.senderId == uid
                ? _selectedSwap!.recipientName
                : _selectedSwap!.senderName)
            : (widget.existingSession != null && uid > 0
                ? widget.existingSession!.participantNameFor(uid)
                : 'Select Mentor'));
    final partnerRole = _selectedPartner?.title ??
        (_selectedSwap != null
            ? (_selectedSwap!.senderId == uid
                ? _selectedSwap!.recipientTitle
                : _selectedSwap!.senderTitle)
            : (widget.existingSession != null && uid > 0
                ? widget.existingSession!.participantRoleFor(uid)
                : 'Firebase Mentor'));

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Header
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
                          color: const Color(0xFFE2E8F0),
                          width: 1.2,
                        ),
                      ),
                      child: const Icon(
                        Icons.chevron_left_rounded,
                        color: Color(0xFF141A28),
                        size: 24,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        _isRescheduling ? 'Reschedule Session' : 'Arrange Session',
                        style: const TextStyle(
                          fontSize: 19,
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
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildPartnerCard(partnerName, partnerRole),
                          const SizedBox(height: 22),

                          _buildSectionTitle('Session Topic'),
                          const SizedBox(height: 10),
                          _buildTextField(
                            controller: _titleController,
                            hint: 'e.g. UI Design & Prompt Engineering Swap',
                            maxLines: 1,
                          ),
                          const SizedBox(height: 22),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _buildSectionTitle('Select Date'),
                              TextButton.icon(
                                onPressed: _pickCalendarDate,
                                icon: const Icon(Icons.calendar_month_rounded, size: 17),
                                label: const Text(
                                  'Pick Date',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF7555F6),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _buildDateStrip(),
                          const SizedBox(height: 22),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _buildSectionTitle('Select Time'),
                              TextButton.icon(
                                onPressed: _pickCustomTime,
                                icon: const Icon(Icons.access_time_rounded, size: 17),
                                label: Text(
                                  _formatTimeOfDay(_selectedTime),
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF7555F6),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _buildTimeSlots(),
                          const SizedBox(height: 22),

                          _buildSectionTitle('Duration'),
                          const SizedBox(height: 10),
                          _buildDurationChips(),
                          const SizedBox(height: 22),

                          _buildSectionTitle('Agenda / Notes (Optional)'),
                          const SizedBox(height: 10),
                          _buildTextField(
                            controller: _notesController,
                            hint: 'Share what you want to cover in this session...',
                            maxLines: 3,
                          ),
                        ],
                      ),
                    ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: (_isSaving || _isLoading) ? null : _saveSession,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.event_available_rounded, size: 20),
                  label: Text(
                    _isRescheduling
                        ? 'Save Changes to Firebase'
                        : 'Confirm & Schedule Session',
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7555F6),
                    foregroundColor: Colors.white,
                    elevation: 4,
                    shadowColor: const Color(0xFF7555F6).withValues(alpha: 0.35),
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
    );
  }

  Widget _buildSectionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        color: Color(0xFF141A28),
      ),
    );
  }

  Widget _buildPartnerCard(String partnerName, String partnerRole) {
    final avatarColor = _selectedPartner?.avatarColor ?? const Color(0xFF7555F6);
    final canChange = !_isRescheduling && widget.swapRequest == null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: avatarColor.withValues(alpha: 0.16),
            child: Text(
              partnerName.isNotEmpty ? partnerName[0].toUpperCase() : 'M',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: avatarColor,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  partnerName,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF141A28),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _selectedSwap != null
                      ? '${_selectedSwap!.offeredSkill} ↔ ${_selectedSwap!.wantedSkill}'
                      : partnerRole,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (canChange)
            TextButton(
              onPressed: _showPartnerPickerSheet,
              child: const Text(
                'Change',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF7555F6),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDateStrip() {
    final days = _dateStrip;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: days.map((d) {
        final selected = _isSameDay(d, _selectedDate);
        final hasExisting = _hasSessionOn(d);
        return GestureDetector(
          onTap: () => setState(() => _selectedDate = d),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 44,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF7555F6) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? const Color(0xFF7555F6) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Column(
              children: [
                Text(
                  _weekdaysShort[d.weekday - 1],
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white70 : const Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${d.day}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.white : const Color(0xFF141A28),
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: hasExisting
                        ? (selected ? Colors.white : const Color(0xFF7555F6))
                        : Colors.transparent,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTimeSlots() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _quickSlots.map((slot) {
        final selected = _selectedTime.hour == slot.hour &&
            _selectedTime.minute == slot.minute;
        return GestureDetector(
          onTap: () => setState(() => _selectedTime = slot),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF7555F6) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? const Color(0xFF7555F6) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Text(
              _formatTimeOfDay(slot),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : const Color(0xFF141A28),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildDurationChips() {
    return Row(
      children: _durations.map((mins) {
        final selected = _durationMinutes == mins;
        return Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _durationMinutes = mins),
            child: Container(
              margin: EdgeInsets.only(right: mins == _durations.last ? 0 : 8),
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFFEEF2FF) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected ? const Color(0xFF4F46E5) : const Color(0xFFE2E8F0),
                  width: selected ? 1.6 : 1.2,
                ),
              ),
              child: Center(
                child: Text(
                  '$mins min',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? const Color(0xFF4F46E5)
                        : const Color(0xFF475569),
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required int maxLines,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        style: const TextStyle(fontSize: 14, color: Color(0xFF141A28)),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13.5),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(14),
        ),
      ),
    );
  }
}
