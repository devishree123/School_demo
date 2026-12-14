part of 'admin_home.dart';

// Staff, staff attendance, staff leave approvals and payroll: live from the database.
// Only the school admin can read or change these (see firestore.rules); a teacher asks for leave
// from their own app.

const _rupee = '₹';

String _money(int v) {
  final s = v.toString();
  if (s.length <= 3) return '$_rupee$s';
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '$_rupee${parts.join(',')},$last3';
}

String _monthLabel(String key) {
  const names = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  final p = key.split('-');
  return '${names[int.parse(p[1]) - 1]} ${p[0]}';
}

void _say(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

String _errorText(Object e) => e is ArgumentError ? '${e.message}' : AuthService.friendly(e);

Widget _loadError(Object e) => _Card(child: Text('Could not load: ${AuthService.friendly(e)}'));

Color _leaveColor(String status) => switch (status) {
      StaffService.approved => const Color(0xFF16A34A),
      StaffService.rejected => const Color(0xFFDC2626),
      StaffService.cancelled => AppColors.muted,
      _ => const Color(0xFFF59E0B),
    };

String _leaveLabel(String status) => switch (status) {
      StaffService.approved => 'Approved',
      StaffService.rejected => 'Rejected',
      StaffService.cancelled => 'Cancelled',
      _ => 'Pending',
    };

// ------------------------------------------------------------ HOME STATS

class _StaffPresentStat extends StatefulWidget {
  const _StaffPresentStat({required this.style});
  final TextStyle style;

  @override
  State<_StaffPresentStat> createState() => _StaffPresentStatState();
}

class _StaffPresentStatState extends State<_StaffPresentStat> {
  final _school = AuthService.profile!.schoolId!;
  late final _staff = StaffService.watchStaff(_school);
  late final _today = StaffService.watchDay(_school, DateTime.now());

  @override
  Widget build(BuildContext context) => StreamBuilder<List<StaffMember>>(
        stream: _staff,
        builder: (context, s) => StreamBuilder<Map<String, bool>>(
          stream: _today,
          builder: (context, d) {
            final staff = s.data ?? const <StaffMember>[];
            final marks = d.data ?? const <String, bool>{};
            if (marks.isEmpty) return Text('Not marked', style: widget.style.copyWith(fontSize: 16));
            final here = staff.where((p) => marks[p.id] == true).length;
            return CountUp(value: here.toDouble(), format: (v) => '${v.round()}/${staff.length}', style: widget.style);
          },
        ),
      );
}

class _LeavePendingStat extends StatefulWidget {
  const _LeavePendingStat({required this.style});
  final TextStyle style;

  @override
  State<_LeavePendingStat> createState() => _LeavePendingStatState();
}

class _LeavePendingStatState extends State<_LeavePendingStat> {
  late final _count = StaffService.watchPendingCount(AuthService.profile!.schoolId!);

  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
        stream: _count,
        builder: (context, s) => CountUp(value: (s.data ?? 0).toDouble(), format: (v) => '${v.round()}', style: widget.style),
      );
}

class _PayrollStat extends StatefulWidget {
  const _PayrollStat({required this.style});
  final TextStyle style;

  @override
  State<_PayrollStat> createState() => _PayrollStatState();
}

class _PayrollStatState extends State<_PayrollStat> {
  final _school = AuthService.profile!.schoolId!;
  late final _staff = StaffService.watchStaff(_school);
  late final _salaries = StaffService.watchSalaries(_school);

  @override
  Widget build(BuildContext context) => StreamBuilder<List<StaffMember>>(
        stream: _staff,
        builder: (context, s) => StreamBuilder<Map<String, int>>(
          stream: _salaries,
          builder: (context, m) {
            final pay = m.data ?? const <String, int>{};
            final total = (s.data ?? const <StaffMember>[]).fold<int>(0, (a, p) => a + (pay[p.id] ?? 0));
            return CountUp(value: total.toDouble(), format: (v) => _money(v.round()), style: widget.style);
          },
        ),
      );
}

/// The bell on the admin's top bar: staff leave waiting for a decision.
class _LeaveBadge extends StatefulWidget {
  const _LeaveBadge({required this.builder});
  final Widget Function(int pending) builder;

  @override
  State<_LeaveBadge> createState() => _LeaveBadgeState();
}

class _LeaveBadgeState extends State<_LeaveBadge> {
  final _school = AuthService.profile?.schoolId;
  late final _count = _school == null ? Stream.value(0) : StaffService.watchPendingCount(_school);

  @override
  Widget build(BuildContext context) => StreamBuilder<int>(stream: _count, builder: (context, s) => widget.builder(s.data ?? 0));
}

// ------------------------------------------------------------ STAFF

class _StaffPage extends StatefulWidget {
  const _StaffPage();

  @override
  State<_StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<_StaffPage> {
  final _school = AuthService.profile!.schoolId!;
  late final _staff = StaffService.watchStaff(_school);

  Future<void> _edit([StaffMember? p]) async {
    final name = TextEditingController(text: p?.name ?? '');
    final job = TextEditingController(text: p?.job ?? '');
    final phone = TextEditingController(text: p?.phone ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(p == null ? 'Add office staff' : 'Edit ${p.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Name'), maxLength: 100),
            TextField(controller: job, decoration: const InputDecoration(labelText: 'Job (e.g. Front office, Driver, Accountant)'), maxLength: 60),
            TextField(controller: phone, decoration: const InputDecoration(labelText: 'Phone (optional)'), keyboardType: TextInputType.phone, maxLength: 20),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (saved != true) return;
    try {
      if (p == null) {
        await StaffService.addOffice(_school, name: name.text, job: job.text, phone: phone.text);
        ActivityLog.log('Added office staff', detail: name.text.trim());
      } else {
        await StaffService.editOffice(_school, p.id, name: name.text, job: job.text, phone: phone.text);
        ActivityLog.log('Edited office staff', detail: name.text.trim());
      }
      if (mounted) _say(context, 'Saved');
    } catch (e) {
      if (mounted) _say(context, _errorText(e));
    }
  }

  Future<void> _remove(StaffMember p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${p.name}?'),
        content: const Text('They are taken off the staff list and payroll. Past attendance and salary payments stay on record.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await StaffService.removeOffice(_school, p.id);
      ActivityLog.log('Removed office staff', detail: p.name);
      if (mounted) _say(context, '${p.name} removed');
    } catch (e) {
      if (mounted) _say(context, _errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<StaffMember>>(
        stream: _staff,
        builder: (context, snap) {
          final list = snap.data ?? const <StaffMember>[];
          final teachers = list.where((p) => p.isTeacher).length;
          return ListView(
            padding: _pad,
            children: [
              const _Title('Staff', sub: 'Teachers (from their logins) and office staff'),
              Row(
                children: [
                  Expanded(child: Text('$teachers teacher${teachers == 1 ? '' : 's'} · ${list.length - teachers} office staff', style: const TextStyle(color: AppColors.muted))),
                  FilledButton.icon(onPressed: () => _edit(), icon: const Icon(Icons.person_add_alt_1_rounded), label: const Text('Add office staff')),
                ],
              ),
              const SizedBox(height: 12),
              if (snap.hasError) _loadError(snap.error!),
              if (!snap.hasData && !snap.hasError) const Center(child: CircularProgressIndicator()),
              if (snap.hasData && list.isEmpty)
                const _Card(child: Text('No staff yet. Teachers appear here when you add their logins under People & logins; add office staff with the button above.')),
              for (final (i, p) in list.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _Card(
                    delayMs: (i * 40).clamp(0, 400),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: Colors.white,
                          child: Text(p.name.isEmpty ? '?' : p.name.substring(0, 1).toUpperCase(),
                              style: const TextStyle(color: AppColors.teal, fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                              Text([p.job, if (p.phone.isNotEmpty) p.phone].join(' · '), style: const TextStyle(color: AppColors.muted)),
                            ],
                          ),
                        ),
                        if (p.isTeacher)
                          const _Pill('Login', AppColors.teal)
                        else ...[
                          IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(p)),
                          IconButton(tooltip: 'Remove', icon: const Icon(Icons.delete_outline), onPressed: () => _remove(p)),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      );
}

// ------------------------------------------------------------ STAFF ATTENDANCE

class _StaffAttendancePage extends StatefulWidget {
  const _StaffAttendancePage();

  @override
  State<_StaffAttendancePage> createState() => _StaffAttendancePageState();
}

class _StaffAttendancePageState extends State<_StaffAttendancePage> {
  final _school = AuthService.profile!.schoolId!;
  late final _staff = StaffService.watchStaff(_school);
  late final _leave = StaffService.watchAllLeave(_school);
  DateTime _day = DateTime.now();
  Map<String, bool>? _marks;
  bool _saved = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _marks = null);
    try {
      final m = await StaffService.watchDay(_school, _day).first;
      if (mounted) {
        setState(() {
          _marks = Map.of(m);
          _saved = m.isNotEmpty;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _marks = {});
        _say(context, _errorText(e));
      }
    }
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(now.year - 1), lastDate: now);
    if (d == null) return;
    _day = d;
    await _load();
  }

  Future<void> _save(List<StaffMember> staff) async {
    setState(() => _busy = true);
    try {
      await StaffService.saveDay(_school, _day, {for (final p in staff) p.id: _marks![p.id] ?? false});
      ActivityLog.log('Saved staff attendance', detail: StaffService.dateKey(_day));
      if (mounted) {
        setState(() => _saved = true);
        _say(context, 'Staff attendance saved for ${StaffService.dateKey(_day)}');
      }
    } catch (e) {
      if (mounted) _say(context, _errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<StaffMember>>(
        stream: _staff,
        builder: (context, snap) => StreamBuilder<List<StaffLeave>>(
          stream: _leave,
          builder: (context, lv) {
            final staff = snap.data ?? const <StaffMember>[];
            final key = StaffService.dateKey(_day);
            final onLeave = {
              for (final l in lv.data ?? const <StaffLeave>[])
                if (l.status == StaffService.approved && l.covers(key)) l.staffUid,
            };
            final marks = _marks;
            final present = marks == null ? 0 : staff.where((p) => marks[p.id] == true).length;
            return ListView(
              padding: _pad,
              children: [
                const _Title('Staff attendance', sub: 'Mark who is in, then save'),
                _Card(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(key, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy, fontSize: 16)),
                            Text(_saved ? 'Saved' : 'Not saved yet', style: TextStyle(color: _saved ? AppColors.teal : AppColors.danger, fontSize: 12)),
                          ],
                        ),
                      ),
                      OutlinedButton.icon(onPressed: _pickDay, icon: const Icon(Icons.calendar_month_rounded), label: const Text('Change day')),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _Card(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(children: [
                        Text('$present', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.teal)),
                        const Text('Present', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                      ]),
                      Column(children: [
                        Text('${staff.length - present}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.danger)),
                        const Text('Absent', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                      ]),
                      Column(children: [
                        Text('${onLeave.length}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFFF59E0B))),
                        const Text('On leave', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                      ]),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (snap.hasError) _loadError(snap.error!),
                if (marks == null || !snap.hasData) const Center(child: CircularProgressIndicator()),
                if (marks != null && snap.hasData && staff.isEmpty) const _Card(child: Text('No staff yet. Add them on the Staff page.')),
                if (marks != null)
                  for (final (i, p) in staff.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _Card(
                        delayMs: (i * 40).clamp(0, 400),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        child: SwitchListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                          activeThumbColor: AppColors.teal,
                          title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                          subtitle: Text(
                            onLeave.contains(p.id) ? 'On approved leave' : (marks[p.id] == true ? 'Present' : 'Absent'),
                            style: TextStyle(
                                color: onLeave.contains(p.id)
                                    ? const Color(0xFFF59E0B)
                                    : (marks[p.id] == true ? AppColors.teal : AppColors.danger)),
                          ),
                          value: marks[p.id] == true,
                          onChanged: (v) => setState(() {
                            marks[p.id] = v;
                            _saved = false;
                          }),
                        ),
                      ),
                    ),
                if (marks != null && staff.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: () => setState(() {
                          for (final p in staff) {
                            marks[p.id] = !onLeave.contains(p.id);
                          }
                          _saved = false;
                        }),
                        child: const Text('Mark everyone present'),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: _busy ? null : () => _save(staff),
                        icon: const Icon(Icons.save_rounded),
                        label: Text(_busy ? 'Saving...' : 'Save attendance'),
                      ),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      );
}

// ------------------------------------------------------------ LEAVE APPROVALS

class _LeavePage extends StatefulWidget {
  const _LeavePage();

  @override
  State<_LeavePage> createState() => _LeavePageState();
}

class _LeavePageState extends State<_LeavePage> {
  final _school = AuthService.profile!.schoolId!;
  late final _leave = StaffService.watchAllLeave(_school);
  bool _pendingOnly = true;

  Future<void> _decide(StaffLeave l, bool approve) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${approve ? 'Approve' : 'Reject'} leave for ${l.staffName}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${l.from} to ${l.to} · ${l.days} day${l.days == 1 ? '' : 's'}'),
            const SizedBox(height: 8),
            TextField(controller: note, decoration: const InputDecoration(labelText: 'Note to the teacher (optional)'), maxLength: 300),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(approve ? 'Approve' : 'Reject')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await StaffService.decideLeave(_school, l, approve: approve, note: note.text);
      ActivityLog.log(approve ? 'Approved staff leave' : 'Rejected staff leave', detail: '${l.staffName} · ${l.from} to ${l.to}');
      if (mounted) _say(context, 'Leave ${approve ? 'approved' : 'rejected'}');
    } catch (e) {
      if (mounted) _say(context, _errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<StaffLeave>>(
        stream: _leave,
        builder: (context, snap) {
          final all = snap.data ?? const <StaffLeave>[];
          final list = _pendingOnly ? all.where((l) => l.status == StaffService.pending).toList() : all;
          return ListView(
            padding: _pad,
            children: [
              const _Title('Leave approvals', sub: 'Teachers ask for leave from their app; approve or reject it here'),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(label: const Text('Waiting'), selected: _pendingOnly, onSelected: (_) => setState(() => _pendingOnly = true)),
                  ChoiceChip(label: const Text('All'), selected: !_pendingOnly, onSelected: (_) => setState(() => _pendingOnly = false)),
                ],
              ),
              const SizedBox(height: 12),
              if (snap.hasError) _loadError(snap.error!),
              if (!snap.hasData && !snap.hasError) const Center(child: CircularProgressIndicator()),
              if (snap.hasData && list.isEmpty)
                _Card(child: Text(_pendingOnly ? 'No leave requests waiting.' : 'No staff leave requests yet.')),
              for (final (i, l) in list.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _Card(
                    delayMs: (i * 40).clamp(0, 400),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(l.staffName, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy))),
                            _Pill(_leaveLabel(l.status), _leaveColor(l.status)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text('${l.from} to ${l.to} · ${l.days} day${l.days == 1 ? '' : 's'}', style: const TextStyle(color: AppColors.navy)),
                        Text(l.reason, style: const TextStyle(color: AppColors.muted)),
                        if (l.decidedByName.isNotEmpty)
                          Text('${_leaveLabel(l.status)} by ${l.decidedByName}${l.adminNote.isEmpty ? '' : ': ${l.adminNote}'}',
                              style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                        if (l.status == StaffService.pending) ...[
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              OutlinedButton(onPressed: () => _decide(l, false), child: const Text('Reject')),
                              const SizedBox(width: 8),
                              FilledButton(onPressed: () => _decide(l, true), child: const Text('Approve')),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      );
}

// ------------------------------------------------------------ PAYROLL

/// Payroll opens only after the admin types their own login password again.
/// It locks again each time they leave the page.
class _PayrollPage extends StatefulWidget {
  const _PayrollPage();

  @override
  State<_PayrollPage> createState() => _PayrollPageState();
}

class _PayrollPageState extends State<_PayrollPage> {
  final _password = TextEditingController();
  bool _open = false;
  bool _busy = false;
  String? _error;

  Future<void> _check() async {
    if (_password.text.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AuthService.confirmPassword(_password.text);
      ActivityLog.log('Opened payroll');
      if (mounted) setState(() => _open = true);
    } catch (_) {
      if (mounted) setState(() => _error = 'Wrong password. Try again.');
      _password.clear();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_open) return const _PayrollContent();
    return ListView(
      padding: _pad,
      children: [
        const _Title('Payroll', sub: 'Type your login password again to see salaries'),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.lock_rounded, color: AppColors.navy, size: 40),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(labelText: 'Your password', errorText: _error),
                onSubmitted: (_) => _check(),
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: _busy ? null : _check, child: Text(_busy ? 'Checking...' : 'Unlock')),
            ],
          ),
        ),
      ],
    );
  }
}

class _PayrollContent extends StatefulWidget {
  const _PayrollContent();

  @override
  State<_PayrollContent> createState() => _PayrollContentState();
}

class _PayrollContentState extends State<_PayrollContent> {
  final _school = AuthService.profile!.schoolId!;
  late final _staff = StaffService.watchStaff(_school);
  late final _salaries = StaffService.watchSalaries(_school);
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late Stream<Map<String, int>> _paid = StaffService.watchPaid(_school, StaffService.monthKey(_month));

  void _moveMonth(int by) {
    final now = DateTime.now();
    final next = DateTime(_month.year, _month.month + by);
    if (next.isAfter(DateTime(now.year, now.month))) return;
    setState(() {
      _month = next;
      _paid = StaffService.watchPaid(_school, StaffService.monthKey(_month));
    });
  }

  Future<void> _setSalary(StaffMember p, int current) async {
    final c = TextEditingController(text: current == 0 ? '' : '$current');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Monthly salary for ${p.name}'),
        content: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Rupees a month', prefixText: '$_rupee '),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    final v = int.tryParse(c.text.replaceAll(RegExp('[^0-9]'), ''));
    if (v == null) {
      if (mounted) _say(context, 'Enter the salary as a whole number of rupees.');
      return;
    }
    try {
      await StaffService.setSalary(_school, p, v);
      ActivityLog.log('Set a salary', detail: p.name);
      if (mounted) _say(context, 'Salary saved');
    } catch (e) {
      if (mounted) _say(context, _errorText(e));
    }
  }

  Future<void> _markPaid(StaffMember p, int amount) async {
    final month = StaffService.monthKey(_month);
    try {
      await StaffService.markPaid(_school, p, month, amount);
      ActivityLog.log('Marked salary paid', detail: '${p.name} · ${_monthLabel(month)}');
      if (mounted) _say(context, '${p.name} marked paid for ${_monthLabel(month)}');
    } catch (e) {
      if (mounted) _say(context, _errorText(e));
    }
  }

  Future<void> _undo(StaffMember p) async {
    final month = StaffService.monthKey(_month);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Undo payment for ${p.name}?'),
        content: Text('Use this only if ${_monthLabel(month)} was marked paid by mistake.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Undo')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await StaffService.undoPaid(_school, p.id, month);
      ActivityLog.log('Undid a salary payment', detail: '${p.name} · ${_monthLabel(month)}');
    } catch (e) {
      if (mounted) _say(context, _errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final monthKey = StaffService.monthKey(_month);
    final now = DateTime.now();
    final isThisMonth = _month.year == now.year && _month.month == now.month;
    return StreamBuilder<List<StaffMember>>(
      stream: _staff,
      builder: (context, s) => StreamBuilder<Map<String, int>>(
        stream: _salaries,
        builder: (context, sal) => StreamBuilder<Map<String, int>>(
          stream: _paid,
          builder: (context, pd) {
            final staff = s.data ?? const <StaffMember>[];
            final salaries = sal.data ?? const <String, int>{};
            final paid = pd.data ?? const <String, int>{};
            final total = staff.fold<int>(0, (a, p) => a + (salaries[p.id] ?? 0));
            final paidTotal = paid.values.fold<int>(0, (a, v) => a + v);
            final error = s.error ?? sal.error ?? pd.error;
            return ListView(
              padding: _pad,
              children: [
                const _Title('Payroll', sub: 'Monthly salaries, and who has been paid'),
                _Card(
                  child: Row(
                    children: [
                      IconButton(tooltip: 'Previous month', icon: const Icon(Icons.chevron_left_rounded), onPressed: () => _moveMonth(-1)),
                      Expanded(
                        child: Text(_monthLabel(monthKey),
                            textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy, fontSize: 16)),
                      ),
                      IconButton(tooltip: 'Next month', icon: const Icon(Icons.chevron_right_rounded), onPressed: isThisMonth ? null : () => _moveMonth(1)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _Card(
                  child: Row(
                    children: [
                      const Icon(Icons.account_balance_wallet_rounded, color: AppColors.teal, size: 30),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Salaries a month', style: TextStyle(color: AppColors.muted)),
                            Text(_money(total), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.navy)),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('Paid this month', style: TextStyle(color: AppColors.muted)),
                          Text(_money(paidTotal), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.teal)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (error != null) _loadError(error),
                if (!s.hasData && error == null) const Center(child: CircularProgressIndicator()),
                if (s.hasData && staff.isEmpty) const _Card(child: Text('No staff yet. Add them on the Staff page.')),
                for (final (i, p) in staff.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _Card(
                      delayMs: (i * 40).clamp(0, 400),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                                Text(p.job, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => _setSalary(p, salaries[p.id] ?? 0),
                            child: Text((salaries[p.id] ?? 0) == 0 ? 'Set salary' : _money(salaries[p.id]!),
                                style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                          ),
                          const SizedBox(width: 6),
                          if (paid.containsKey(p.id))
                            InkWell(
                              onLongPress: () => _undo(p),
                              onTap: () => _say(context, 'Paid ${_money(paid[p.id]!)}. Press and hold to undo.'),
                              child: const _Pill('Paid', Color(0xFF16A34A)),
                            )
                          else
                            FilledButton(
                              onPressed: (salaries[p.id] ?? 0) == 0 ? null : () => _markPaid(p, salaries[p.id]!),
                              child: const Text('Mark paid'),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
