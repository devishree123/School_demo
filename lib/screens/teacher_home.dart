import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../services/activity_log.dart';
import '../services/attendance_service.dart';
import '../services/auth_service.dart';
import '../services/bus_service.dart';
import '../services/chat_service.dart';
import '../services/event_service.dart';
import '../services/file_service.dart';
import '../services/focus_service.dart';
import '../services/homework_service.dart';
import '../services/leave_service.dart';
import '../services/marks_service.dart';
import '../services/meeting_service.dart';
import '../services/quiz_service.dart';
import '../services/review_service.dart';
import '../services/staff_service.dart';
import '../services/teacher_review_service.dart';
import '../services/timetable_service.dart';
import '../theme.dart';
import '../widgets/school_brand_widgets.dart';
import '../widgets/bus_map.dart';
import '../widgets/chat_view.dart';
import '../widgets/events_view.dart';
import '../widgets/file_chips.dart';
import '../widgets/notifications_view.dart';
import '../widgets/motion.dart';

const _pad = EdgeInsets.fromLTRB(16, 12, 16, 24);

// Same box colours as the parent and admin apps
const _pink = Color(0xFFBAE6FD);
const _pinkSelected = Color(0xFF7DD3FC);
const _pinkEdge = Color(0xFF7DD3FC);

class _Section {
  const _Section(this.label, this.icon);
  final String label;
  final IconData icon;
}

const _sections = <_Section>[
  _Section('Home', Icons.home_rounded),
  _Section('Class attendance', Icons.how_to_reg_rounded),
  _Section('Homework', Icons.menu_book_rounded),
  _Section('Marks', Icons.edit_note_rounded),
  _Section('Timetable', Icons.schedule_rounded),
  _Section('Messages', Icons.chat_bubble_outline_rounded),
  _Section('Student reviews', Icons.star_rounded),
  _Section('Leave requests', Icons.beach_access_outlined),
  _Section('Meetings', Icons.event_available_outlined),
  _Section('Alerts', Icons.notifications_rounded),
  _Section('Events & exams', Icons.event_note_rounded),
  _Section('My classes', Icons.groups_rounded),
  _Section('Bus trip', Icons.directions_bus_rounded),
  _Section('Online tests', Icons.quiz_outlined),
  _Section('Feedback from students', Icons.reviews_outlined),
  _Section('My leave', Icons.flight_takeoff_rounded),
];


void _demo(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

class TeacherHome extends StatefulWidget {
  const TeacherHome({super.key});

  @override
  State<TeacherHome> createState() => _TeacherHomeState();
}

class _TeacherHomeState extends State<TeacherHome> {
  int _tab = 0;
  NotificationHub? _hub;

  /// Opens a section by its label (used by alerts).
  void _openSection(String label) {
    if (label == 'Message parents') label = 'Messages'; // older alerts
    final i = _sections.indexWhere((s) => s.label == label);
    if (i >= 0) _go(i);
  }

  @override
  void dispose() {
    _hub?.dispose();
    super.dispose();
  }

  void _go(int i) {
    setState(() => _tab = i);
    ActivityLog.log('Opened ${_sections[i].label}');
  }

  @override
  void initState() {
    super.initState();
    ActivityLog.log('Signed in');
    final schoolId = AuthService.profile?.schoolId;
    if (schoolId != null) {
      _hub = NotificationHub(schoolId: schoolId)
        ..onNew = (n) {
          if (mounted) showNewAlert(context, n, _openSection);
        };
    }
  }

  Widget _page() {
    switch (_tab) {
      case 0:
        return _TeacherDashboard(onOpen: _go);
      case 1:
        return const _ClassAttendancePage();
      case 2:
        return const _HomeworkPage();
      case 3:
        return const _MarksPage();
      case 4:
        return const _TimetablePage();
      case 6:
        return const _StudentReviewsPage();
      case 7:
        return const _LeaveRequestsPage();
      case 8:
        return const _MeetingsPage();
      case 9:
        return ListView(
          padding: _pad,
          children: [
            const _Title('Alerts', sub: 'Leave requests, meeting requests and messages from parents'),
            AlertList(hub: _hub, onOpen: _openSection),
          ],
        );
      case 10:
        return const _EventsPage();
      case 11:
        return const _ClassListPage();
      case 12:
        return const _BusTripPage();
      case 13:
        return const _QuizzesPage();
      case 14:
        return const _FeedbackPage();
      case 15:
        return const _MyLeavePage();
      default:
        return const _MessageParentsPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 800;
    return Scaffold(
      backgroundColor: AppColors.bg,
      drawer: wide
          ? null
          : Drawer(
              child: SafeArea(
                child: _SideList(
                  selected: _tab,
                  onSelect: (i) {
                    Navigator.pop(context);
                    _go(i);
                  },
                ),
              ),
            ),
      body: SafeArea(
        child: Column(
          children: [
            Builder(
              builder: (ctx) => _TopBar(
                onMenu: wide ? null : () => Scaffold.of(ctx).openDrawer(),
                bell: AlertBell(hub: _hub, onTap: () => _openSection('Alerts')),
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  if (wide)
                    SizedBox(
                      width: 230,
                      child: _SideList(selected: _tab, onSelect: _go),
                    ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(anim),
                          child: child,
                        ),
                      ),
                      child: KeyedSubtree(key: ValueKey(_tab), child: _page()),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ shared pieces

class _TopBar extends StatelessWidget {
  const _TopBar({this.onMenu, required this.bell});
  final VoidCallback? onMenu;
  final Widget bell;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 12, 8),
      child: Row(
        children: [
          if (onMenu != null)
            IconButton(onPressed: onMenu, icon: const Icon(Icons.menu_rounded, color: AppColors.navy)),
          const SizedBox(width: 4),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [AppColors.teal, AppColors.navy2]),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: AppColors.teal.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: const Center(child: SchoolLogoBox()),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SchoolNameText(style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.navy)),
                const Text('TEACHER', style: TextStyle(fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700, color: AppColors.teal)),
              ],
            ),
          ),
          bell,
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.navy2,
            child: Text(_initial(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

/// The sections as a vertical list, one per row.
class _SideList extends StatelessWidget {
  const _SideList({required this.selected, required this.onSelect});
  final int selected;
  final void Function(int) onSelect;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      itemCount: _sections.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final s = _sections[i];
        final on = i == selected;
        return Material(
          color: on ? _pinkSelected : _pink,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onSelect(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(s.icon, size: 18, color: AppColors.navy),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      s.label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Light blue box used across the teacher app. Each box rises into place.
class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(16), this.delayMs = 0});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    return RiseIn(
      delayMs: delayMs,
      child: Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: _pink,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _pinkEdge),
          boxShadow: [BoxShadow(color: AppColors.navy.withValues(alpha: 0.06), blurRadius: 14, offset: const Offset(0, 5))],
        ),
        child: child,
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text, {this.sub});
  final String text;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    return RiseIn(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.navy)),
            if (sub != null) Text(sub!, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ 1. HOME

class _TeacherDashboard extends StatelessWidget {
  const _TeacherDashboard({required this.onOpen});
  final void Function(int) onOpen;

  static const _statStyle = TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.navy);

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: _pad,
      children: [
        RiseIn(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppColors.teal, AppColors.navy2], begin: Alignment.topLeft, end: Alignment.bottomRight),
                boxShadow: [BoxShadow(color: AppColors.navy2.withValues(alpha: 0.30), blurRadius: 20, offset: const Offset(0, 10))],
              ),
              child: const _TeacherHeader(),
            ),
          ),
        ),
        const SizedBox(height: 14),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: MediaQuery.sizeOf(context).width >= 800 ? 4 : 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 2.0,
          children: [
            _stat(Icons.how_to_reg_rounded, const Color(0xFF16A34A),
                const _TodayAttendance(style: _statStyle), 'Present today (your class)', 0),
            _stat(Icons.menu_book_rounded, const Color(0xFFF97316),
                const _HomeworkCount(style: _statStyle), 'Homework posted', 80),
            _stat(Icons.edit_note_rounded, const Color(0xFF7C3AED),
                const _TestCount(style: _statStyle), 'Tests created', 160),
            _stat(Icons.schedule_rounded, const Color(0xFF0891B2),
                const _NextClass(style: _statStyle), 'Next class today', 240),
          ],
        ),
        ..._teacherExtras(context, onOpen),
      ],
    );
  }

  Widget _stat(IconData icon, Color color, Widget value, String label, int delay) => _Card(
        delayMs: delay,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  value,
                  Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                ],
              ),
            ),
          ],
        ),
      );
}

// ------------------------------------------------------------ 2. CLASS ATTENDANCE

/// Only the class in-charge sees their class's students here and marks attendance.
/// It is saved per day; other teachers see a short note instead.
class _ClassAttendancePage extends StatefulWidget {
  const _ClassAttendancePage();

  @override
  State<_ClassAttendancePage> createState() => _ClassAttendancePageState();
}

class _ClassAttendancePageState extends State<_ClassAttendancePage> {
  String get _schoolId => AuthService.profile!.schoolId!;
  bool _loading = true;
  String? _error;
  String _classId = '';
  List<String> _inCharge = const [];
  List<ClassStudent> _students = [];
  DateTime _day = DateTime.now();
  Map<String, bool> _present = {};
  bool _savedBefore = false;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final t = await TimetableService.teacherInfo();
      if (t.inCharge.isEmpty) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      _inCharge = t.inCharge;
      await _openClass(t.inCharge.first);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = AuthService.friendly(e);
        });
      }
    }
  }

  /// Switches to another class this teacher is in charge of.
  Future<void> _openClass(String classId) async {
    if (_dirty && classId != _classId) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Leave without saving?'),
          content: Text('Attendance for ${TimetableService.labelFor(_classId)} is not saved yet.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Stay')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Leave')),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _loading = true);
    _classId = classId;
    _students = await AttendanceService.students(_schoolId, classId);
    await _loadDay();
  }

  /// Children on approved leave on [_day] (from leave requests).
  Set<String> _onLeave = const {};

  Future<void> _loadDay() async {
    setState(() => _loading = true);
    final saved = await AttendanceService.load(_schoolId, _classId, _day);
    Set<String> onLeave = const {};
    try {
      onLeave = await LeaveService.onLeave(_schoolId, _classId, _day);
    } catch (_) {} // attendance still works if leave requests cannot be read
    if (!mounted) return;
    setState(() {
      _savedBefore = saved != null;
      _onLeave = onLeave;
      _present = {for (final s in _students) s.uid: saved?[s.uid] ?? !onLeave.contains(s.uid)};
      _dirty = false;
      _loading = false;
    });
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: now.subtract(const Duration(days: 60)),
      lastDate: now,
    );
    if (d == null) return;
    _day = d;
    await _loadDay();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await AttendanceService.save(_schoolId, _classId, _day, _students, _present, onLeave: _onLeave);
      final absent = _students.where((s) => _present[s.uid] == false).map((s) => s.name).toList();
      ActivityLog.log('Saved attendance',
          detail: '${TimetableService.labelFor(_classId)} · ${AttendanceService.dateKey(_day)} · '
              '${absent.isEmpty ? 'all present' : 'absent: ${absent.join(', ')}'}');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
        _savedBefore = true;
      });
      _demo(context, 'Attendance saved for ${AttendanceService.dateKey(_day)}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _demo(context, AuthService.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ListView(padding: _pad, children: [_Card(child: Text(_error!))]);
    if (_classId.isEmpty) {
      return ListView(
        padding: _pad,
        children: const [
          _Title('Class attendance'),
          _Card(
            child: Row(
              children: [
                Icon(Icons.lock_rounded, color: AppColors.navy),
                SizedBox(width: 12),
                Expanded(
                  child: Text('Only a class in-charge marks attendance. You are not the in-charge of a class.',
                      style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.navy)),
                ),
              ],
            ),
          ),
        ],
      );
    }
    final present = _students.where((s) => _present[s.uid] != false).length;
    final isToday = AttendanceService.dateKey(_day) == AttendanceService.dateKey(DateTime.now());
    return ListView(
      padding: _pad,
      children: [
        _Title('Class attendance', sub: '${TimetableService.labelFor(_classId)} · you are the class in-charge'),
        if (_inCharge.length > 1) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in _inCharge)
                ChoiceChip(label: Text(TimetableService.labelFor(c)), selected: c == _classId, onSelected: (_) => _openClass(c)),
            ],
          ),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: _pickDay,
              icon: const Icon(Icons.calendar_month_rounded),
              label: Text(isToday ? 'Today · ${AttendanceService.dateKey(_day)}' : AttendanceService.dateKey(_day)),
            ),
            Chip(
              avatar: Icon(_savedBefore ? Icons.cloud_done_rounded : Icons.cloud_off_rounded, size: 18),
              label: Text(_dirty ? 'Changes not saved' : (_savedBefore ? 'Saved' : 'Not taken yet')),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _Card(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Column(children: [
                Text('$present', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.teal)),
                const Text('Present', style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ]),
              Column(children: [
                Text('${_students.length - present}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.danger)),
                const Text('Absent', style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ]),
              Column(children: [
                Text('${_students.length}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.navy)),
                const Text('Students', style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_students.isEmpty) const _Card(child: Text('No students in this class yet.')),
        for (var i = 0; i < _students.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Card(
              delayMs: i * 50,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                activeThumbColor: AppColors.teal,
                secondary: CircleAvatar(
                  backgroundColor: Colors.white,
                  child: Text(_students[i].rollNo, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.teal)),
                ),
                title: Text(_students[i].name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                subtitle: Text(
                  _present[_students[i].uid] != false ? 'Present' : (_onLeave.contains(_students[i].uid) ? 'On leave' : 'Absent'),
                  style: TextStyle(color: _present[_students[i].uid] != false ? AppColors.teal : AppColors.danger),
                ),
                value: _present[_students[i].uid] != false,
                onChanged: _saving
                    ? null
                    : (v) => setState(() {
                          _present[_students[i].uid] = v;
                          _dirty = true;
                        }),
              ),
            ),
          ),
        if (_students.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: _saving || (!_dirty && _savedBefore) ? null : _save,
              icon: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.save_rounded),
              label: Text(_savedBefore ? 'Save changes' : 'Save attendance'),
            ),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------ 3. HOMEWORK

class _HomeworkPage extends StatefulWidget {
  const _HomeworkPage();

  @override
  State<_HomeworkPage> createState() => _HomeworkPageState();
}

class _HomeworkPageState extends State<_HomeworkPage> {
  String get _schoolId => AuthService.profile!.schoolId!;

  /// The classes and subjects this teacher teaches (users/{uid}.teaching, set by the teacher setup).
  List<({String classId, String subject})> _teaching = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTeaching();
  }

  Future<void> _loadTeaching() async {
    try {
      final d = (await AuthService.db.collection('users').doc(AuthService.profile!.uid).get()).data() ?? {};
      final list = [
        for (final t in (d['teaching'] as List<dynamic>? ?? const []))
          if (t is Map) (classId: '${t['classId'] ?? ''}', subject: '${t['subject'] ?? ''}'),
      ]..sort((a, b) => '${a.classId}${a.subject}'.compareTo('${b.classId}${b.subject}'));
      if (mounted) setState(() => _teaching = list);
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.friendly(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _post() async {
    if (_teaching.isEmpty) {
      _demo(context, 'No class is assigned to you yet. Please ask the school admin.');
      return;
    }
    final task = TextEditingController();
    var target = _teaching.first;
    DateTime? dueDate;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Post homework'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<({String classId, String subject})>(
                  initialValue: target,
                  decoration: const InputDecoration(labelText: 'Class and subject'),
                  items: [
                    for (final t in _teaching)
                      DropdownMenuItem(value: t, child: Text('${t.subject} · ${TimetableService.labelFor(t.classId)}')),
                  ],
                  onChanged: (v) => setD(() => target = v ?? target),
                ),
                const SizedBox(height: 8),
                TextField(controller: task, maxLines: 3, maxLength: 2000, decoration: const InputDecoration(labelText: 'Task')),
                Row(
                  children: [
                    Expanded(child: Text(dueDate == null ? 'Due date: not set' : 'Due: ${_fmtDate(dueDate!)}')),
                    TextButton.icon(
                      icon: const Icon(Icons.event, size: 18),
                      label: const Text('Pick date'),
                      onPressed: () async {
                        final now = DateTime.now();
                        final d = await showDatePicker(
                          context: ctx,
                          initialDate: now.add(const Duration(days: 1)),
                          firstDate: DateTime(now.year, now.month, now.day),
                          lastDate: now.add(const Duration(days: 365)),
                        );
                        if (d != null) setD(() => dueDate = d);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Post')),
          ],
        ),
      ),
    );
    if (ok != true || task.text.trim().isEmpty) return;
    try {
      await HomeworkService.post(
        schoolId: _schoolId,
        classId: target.classId,
        subject: target.subject,
        task: task.text.trim(),
        dueDate: dueDate,
      );
      ActivityLog.log('Posted homework',
          detail: '${target.subject} · ${TimetableService.labelFor(target.classId)}: ${task.text.trim()}');
      if (mounted) _demo(context, 'Homework posted to ${TimetableService.labelFor(target.classId)}');
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  Future<void> _attach(Homework h) async {
    try {
      if (await FileService.attachToHomework(_schoolId, h.id, h.attachments.length)) {
        ActivityLog.log('Attached a homework file', detail: '${h.subject}: ${h.task}');
      }
    } catch (e) {
      if (mounted) _demo(context, e is StateError ? e.message : AuthService.friendly(e));
    }
  }

  Future<void> _removeFile(Homework h, StoredFile f) async {
    try {
      await FileService.remove(_schoolId, 'homework', h.id, 'attachments', f);
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  Future<void> _delete(Homework h) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove homework?'),
        content: Text('"${h.task}" will be removed for ${TimetableService.labelFor(h.classId)}.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await HomeworkService.delete(_schoolId, h.id);
      await FileService.removeAll(h.attachments);
      ActivityLog.log('Removed homework', detail: '${h.subject}: ${h.task}');
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: _pad,
      children: [
        const _Title('Homework', sub: 'Posted to parents and students'),
        if (_error != null) _Card(child: Text('Could not load your classes: $_error')),
        if (!_loading && _error == null && _teaching.isEmpty)
          const _Card(child: Text('No class is assigned to you yet, so you cannot post homework. Please ask the school admin.')),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _loading ? null : _post,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Post homework'),
          ),
        ),
        const SizedBox(height: 12),
        StreamBuilder<List<Homework>>(
          stream: HomeworkService.watchMine(_schoolId),
          builder: (context, snap) {
            if (snap.hasError) return _Card(child: Text('Could not load homework: ${AuthService.friendly(snap.error!)}'));
            if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
            final list = snap.data!;
            if (list.isEmpty) return const _Card(child: Text('You have not posted any homework yet.'));
            return Column(
              children: [
                for (var i = 0; i < list.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _Card(
                      delayMs: i * 60,
                      child: Row(
                        children: [
                          const CircleAvatar(
                            backgroundColor: Colors.white,
                            child: Icon(Icons.menu_book_rounded, color: Color(0xFFF97316), size: 18),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${list[i].subject} · ${TimetableService.labelFor(list[i].classId)}',
                                    style: const TextStyle(color: Color(0xFFF97316), fontWeight: FontWeight.w700, fontSize: 13)),
                                Text(list[i].task, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                                Text('Due: ${list[i].due}', style: const TextStyle(color: AppColors.muted)),
                                FileChips(files: list[i].attachments, onRemove: (f) => _removeFile(list[i], f)),
                                if (FileService.enabled && list[i].attachments.length < FileService.maxFilesPerItem)
                                  TextButton.icon(
                                    style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                                    onPressed: () => _attach(list[i]),
                                    icon: const Icon(Icons.attach_file_rounded, size: 18),
                                    label: const Text('Attach file'),
                                  ),
                                FutureBuilder<({int done, int total})>(
                                  future: HomeworkService.progress(_schoolId, list[i].id, list[i].classId),
                                  builder: (context, p) => Text(
                                    p.hasData ? '${p.data!.done} of ${p.data!.total} children done' : ' ',
                                    style: const TextStyle(color: AppColors.teal, fontSize: 12, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove',
                            icon: const Icon(Icons.delete_outline, color: AppColors.muted),
                            onPressed: () => _delete(list[i]),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// How much homework the signed-in teacher has posted (for the home page).
class _HomeworkCount extends StatelessWidget {
  const _HomeworkCount({required this.style});
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final schoolId = AuthService.profile?.schoolId;
    if (schoolId == null) return Text('0', style: style);
    return StreamBuilder<List<Homework>>(
      stream: HomeworkService.watchMine(schoolId),
      builder: (context, snap) => CountUp(
        value: (snap.data?.length ?? 0).toDouble(),
        format: (v) => '${v.round()}',
        style: style,
      ),
    );
  }
}

// ------------------------------------------------------------ 4. MARKS

class _MarksPage extends StatefulWidget {
  const _MarksPage();

  @override
  State<_MarksPage> createState() => _MarksPageState();
}

class _MarksPageState extends State<_MarksPage> {
  String get _schoolId => AuthService.profile!.schoolId!;
  late final Stream<List<Assessment>> _tests = MarksService.watchMine(_schoolId);
  String? _openId; // the test whose marks are being entered

  Future<List<({String classId, String subject})>> _teaching() async {
    final d = (await AuthService.db.collection('users').doc(AuthService.profile!.uid).get()).data() ?? {};
    return [
      for (final t in (d['teaching'] as List<dynamic>? ?? const []))
        if (t is Map) (classId: '${t['classId'] ?? ''}', subject: '${t['subject'] ?? ''}'),
    ]..sort((a, b) => '${a.classId}${a.subject}'.compareTo('${b.classId}${b.subject}'));
  }

  Future<void> _newTest() async {
    final teaching = await _teaching();
    if (!mounted) return;
    if (teaching.isEmpty) {
      _demo(context, 'No class is assigned to you yet. Please ask the school admin.');
      return;
    }
    final name = TextEditingController(text: 'Unit Test 1');
    final max = TextEditingController(text: '100');
    var target = teaching.first;
    var term = MarksService.terms.first;
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('New test'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<({String classId, String subject})>(
                  initialValue: target,
                  decoration: const InputDecoration(labelText: 'Class and subject'),
                  items: [
                    for (final t in teaching)
                      DropdownMenuItem(value: t, child: Text('${t.subject} · ${TimetableService.labelFor(t.classId)}')),
                  ],
                  onChanged: (v) => setD(() => target = v ?? target),
                ),
                TextField(controller: name, decoration: const InputDecoration(labelText: 'Test name')),
                DropdownButtonFormField<String>(
                  initialValue: term,
                  decoration: const InputDecoration(labelText: 'Term'),
                  items: [for (final t in MarksService.terms) DropdownMenuItem(value: t, child: Text(t))],
                  onChanged: (v) => setD(() => term = v ?? term),
                ),
                TextField(
                  controller: max,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Out of (maximum marks)'),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!, style: const TextStyle(color: AppColors.danger)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final m = num.tryParse(max.text.trim());
                if (name.text.trim().isEmpty || m == null || m <= 0 || m > 1000) {
                  setD(() => error = 'Give the test a name and maximum marks between 1 and 1000.');
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      final id = await MarksService.createAssessment(
        schoolId: _schoolId,
        classId: target.classId,
        subject: target.subject,
        name: name.text.trim(),
        term: term,
        maxMarks: num.parse(max.text.trim()),
        date: DateTime.now(),
      );
      ActivityLog.log('Created a test', detail: '${name.text.trim()} · ${target.subject} · ${TimetableService.labelFor(target.classId)}');
      if (mounted) setState(() => _openId = id);
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: _pad,
      children: [
        const _Title('Marks', sub: 'Create a test, enter marks, then publish them to parents'),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(onPressed: _newTest, icon: const Icon(Icons.add, size: 18), label: const Text('New test')),
        ),
        const SizedBox(height: 12),
        StreamBuilder<List<Assessment>>(
          stream: _tests,
          builder: (context, snap) {
            if (snap.hasError) return _Card(child: Text('Could not load your tests: ${AuthService.friendly(snap.error!)}'));
            if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
            final tests = snap.data!;
            if (tests.isEmpty) return const _Card(child: Text('No tests yet. Tap "New test" to start.'));
            final open = tests.where((t) => t.id == _openId).firstOrNull;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final t in tests)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _Card(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        selected: t.id == _openId,
                        title: Text('${t.name} · ${t.subject}',
                            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                        subtitle: Text('${TimetableService.labelFor(t.classId)} · ${t.term} · out of ${t.maxMarks}'),
                        trailing: Chip(
                          label: Text(t.published ? 'Published' : 'Draft'),
                          backgroundColor: t.published ? AppColors.teal.withValues(alpha: 0.15) : null,
                        ),
                        onTap: () => setState(() => _openId = t.id == _openId ? null : t.id),
                      ),
                    ),
                  ),
                if (open != null) ...[
                  const SizedBox(height: 8),
                  _MarksEntry(key: ValueKey(open.id), schoolId: _schoolId, test: open, onDeleted: () => setState(() => _openId = null)),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Entering the marks of one test.
class _MarksEntry extends StatefulWidget {
  const _MarksEntry({super.key, required this.schoolId, required this.test, required this.onDeleted});
  final String schoolId;
  final Assessment test;
  final VoidCallback onDeleted;

  @override
  State<_MarksEntry> createState() => _MarksEntryState();
}

class _MarksEntryState extends State<_MarksEntry> {
  List<ClassStudent> _students = const [];
  final _fields = <String, TextEditingController>{};
  final _absent = <String>{};
  bool _loading = true;
  bool _busy = false;
  String? _error;

  Assessment get _t => widget.test;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final students = await AttendanceService.students(widget.schoolId, _t.classId);
      final saved = await MarksService.marksFor(widget.schoolId, _t);
      for (final s in students) {
        final m = saved[s.uid];
        _fields[s.uid] = TextEditingController(text: m?.marks == null ? '' : _fmt(m!.marks!));
        if (m?.absent == true) _absent.add(s.uid);
      }
      if (mounted) setState(() => _students = students);
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.friendly(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static String _fmt(num n) => n == n.roundToDouble() ? '${n.round()}' : '$n';

  /// Checks and saves the marks. Returns false (and says why) if any mark is not valid.
  Future<bool> _save() async {
    final marks = <String, num?>{};
    for (final s in _students) {
      if (_absent.contains(s.uid)) continue;
      final text = _fields[s.uid]!.text.trim();
      if (text.isEmpty) continue;
      final n = num.tryParse(text);
      if (n == null || n < 0 || n > _t.maxMarks) {
        _demo(context, '${s.name}: marks must be a number from 0 to ${_fmt(_t.maxMarks)}.');
        return false;
      }
      marks[s.uid] = n;
    }
    setState(() => _busy = true);
    try {
      await MarksService.saveMarks(widget.schoolId, _t, marks, absent: _absent);
      ActivityLog.log('Saved marks', detail: '${_t.name} · ${_t.subject} · ${TimetableService.labelFor(_t.classId)}');
      if (mounted) _demo(context, 'Marks saved for ${_t.name}');
      return true;
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publish(bool publish) async {
    if (publish && !await _save()) return; // publish what is on screen
    setState(() => _busy = true);
    try {
      await MarksService.setPublished(widget.schoolId, _t, publish);
      ActivityLog.log(publish ? 'Published marks' : 'Hid marks', detail: '${_t.name} · ${_t.subject}');
      if (mounted) _demo(context, publish ? 'Parents can now see ${_t.name}' : '${_t.name} is hidden from parents');
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this test?'),
        content: Text('${_t.name} and all its marks will be removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await MarksService.deleteAssessment(widget.schoolId, _t);
      ActivityLog.log('Deleted a test', detail: '${_t.name} · ${_t.subject}');
      widget.onDeleted();
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${_t.name} · ${_t.subject} · ${TimetableService.labelFor(_t.classId)}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.navy)),
          Text('${_t.term} · out of ${_fmt(_t.maxMarks)} · ${_t.published ? 'parents can see these marks' : 'draft: parents cannot see these marks yet'}',
              style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 12),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (_error != null) Text('Could not load the class: $_error'),
          if (!_loading && _error == null && _students.isEmpty) const Text('This class has no students yet.'),
          for (final s in _students)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(width: 44, child: Text(s.rollNo, style: const TextStyle(color: AppColors.muted))),
                  Expanded(child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy))),
                  SizedBox(
                    width: 90,
                    child: TextField(
                      controller: _fields[s.uid],
                      enabled: !_absent.contains(s.uid),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(isDense: true, border: const OutlineInputBorder(), hintText: '0-${_fmt(_t.maxMarks)}'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilterChip(
                    label: const Text('Absent'),
                    selected: _absent.contains(s.uid),
                    onSelected: (v) => setState(() => v ? _absent.add(s.uid) : _absent.remove(s.uid)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton.icon(
                onPressed: _busy ? null : _delete,
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Delete test'),
              ),
              OutlinedButton(onPressed: _busy || _students.isEmpty ? null : _save, child: const Text('Save marks')),
              FilledButton(
                onPressed: _busy || _students.isEmpty ? null : () => _publish(!_t.published),
                child: Text(_t.published ? 'Hide from parents' : 'Save and publish'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// How many tests the signed-in teacher has created (for the home page).
class _TestCount extends StatelessWidget {
  const _TestCount({required this.style});
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final schoolId = AuthService.profile?.schoolId;
    if (schoolId == null) return Text('0', style: style);
    return StreamBuilder<List<Assessment>>(
      stream: MarksService.watchMine(schoolId),
      builder: (context, snap) => CountUp(value: (snap.data?.length ?? 0).toDouble(), format: (v) => '${v.round()}', style: style),
    );
  }
}

// ------------------------------------------------------------ 5. TIMETABLE

/// Teachers see the timetables of the classes they teach. Only a class's in-charge can change it;
/// students of that class see it straight away on their Timetable page.
class _TimetablePage extends StatefulWidget {
  const _TimetablePage();

  @override
  State<_TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends State<_TimetablePage> {
  String get _schoolId => AuthService.profile!.schoolId!;
  String get _myUid => AuthService.profile?.uid ?? '';
  List<String> _classes = [];
  Set<String> _inCharge = const {};
  String? _classId;
  ClassInfo? _info;
  String _day = TimetableService.today();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    TimetableService.teacherInfo().then((t) {
      if (!mounted) return;
      final classes = [...t.classes];
      for (final c in t.inCharge.reversed) {
        if (!classes.contains(c)) classes.insert(0, c);
      }
      setState(() {
        _classes = classes;
        _inCharge = t.inCharge.toSet();
        _loading = false;
      });
      final first = t.inChargeOf.isNotEmpty ? t.inChargeOf : (classes.isEmpty ? null : classes.first);
      if (first != null) _open(first);
    }).catchError((_) {
      if (mounted) setState(() => _loading = false);
    });
  }

  Future<void> _open(String classId) async {
    setState(() {
      _classId = classId;
      _info = null;
    });
    try {
      final info = await TimetableService.classInfo(_schoolId, classId);
      if (mounted && _classId == classId) setState(() => _info = info);
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  bool get _canEdit => _info != null && _info!.classTeacherUid == _myUid;

  String _fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  TimeOfDay _parse(String s, TimeOfDay fallback) {
    final p = s.split(':');
    if (p.length != 2) return fallback;
    return TimeOfDay(hour: int.tryParse(p[0]) ?? fallback.hour, minute: int.tryParse(p[1]) ?? fallback.minute);
  }

  /// Add a new period ([index] null) or edit an existing one.
  Future<void> _editPeriod(List<Period> periods, {int? index}) async {
    final info = _info!;
    final old = index == null ? null : periods[index];
    var start = _parse(old?.start ?? (periods.isEmpty ? '09:00' : periods.last.end), const TimeOfDay(hour: 9, minute: 0));
    var end = _parse(old?.end ?? '', TimeOfDay(hour: (start.hour + (start.minute + 45) ~/ 60) % 24, minute: (start.minute + 45) % 60));
    String? subject = old != null && info.subjectNames.contains(old.subject) ? old.subject : null;
    String? teacherUid = subject == null ? null : old?.teacherUid;
    if (subject != null && !info.teachersFor(subject).any((t) => t.teacherUid == teacherUid)) teacherUid = null;
    String? error;
    bool busy = false;
    final others = [...periods];
    if (index != null) others.removeAt(index);

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final teachers = subject == null ? const <({String subject, String teacherName, String teacherUid})>[] : info.teachersFor(subject!);
          Widget timeButton(String label, TimeOfDay value, ValueChanged<TimeOfDay> onPick) => Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.schedule_rounded, size: 18),
                  label: Text('$label  ${_fmt(value)}'),
                  onPressed: busy
                      ? null
                      : () async {
                          final t = await showTimePicker(context: ctx, initialTime: value);
                          if (t != null) setD(() => onPick(t));
                        },
                ),
              );

          Future<void> save() async {
            if (subject == null || teacherUid == null) {
              setD(() => error = 'Choose the subject and the teacher.');
              return;
            }
            if (_fmt(end).compareTo(_fmt(start)) <= 0) {
              setD(() => error = 'The end time must be after the start time.');
              return;
            }
            final t = teachers.firstWhere((x) => x.teacherUid == teacherUid);
            final p = Period(start: _fmt(start), end: _fmt(end), subject: subject!, teacherName: t.teacherName, teacherUid: t.teacherUid);
            setD(() {
              busy = true;
              error = null;
            });
            try {
              final problem = await TimetableService.clash(_schoolId, _classId!, _day, p, others);
              if (problem != null) {
                setD(() {
                  busy = false;
                  error = problem;
                });
                return;
              }
              final next = [...others, p]..sort((a, b) => a.start.compareTo(b.start));
              await TimetableService.saveDay(_schoolId, _classId!, _day, next);
              ActivityLog.log('Updated timetable', detail: '${TimetableService.labelFor(_classId!)} · $_day · ${p.start} ${p.subject}');
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) _demo(context, 'Saved ${p.subject} (${p.teacherName}) at ${p.start} on $_day');
            } catch (e) {
              setD(() {
                busy = false;
                error = AuthService.friendly(e);
              });
            }
          }

          return AlertDialog(
            title: Text('${index == null ? 'Add' : 'Edit'} period · ${TimetableService.labelFor(_classId!)} · $_day'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(children: [
                    timeButton('From', start, (t) => start = t),
                    const SizedBox(width: 8),
                    timeButton('To', end, (t) => end = t),
                  ]),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: subject,
                    decoration: const InputDecoration(labelText: 'Subject'),
                    items: [for (final s in info.subjectNames) DropdownMenuItem(value: s, child: Text(s))],
                    onChanged: busy
                        ? null
                        : (v) => setD(() {
                              subject = v;
                              final list = v == null ? const [] : info.teachersFor(v);
                              // only one teacher for the subject: pick them straight away
                              teacherUid = list.length == 1 ? list.first.teacherUid : null;
                              error = null;
                            }),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    key: ValueKey(subject), // rebuild when the subject changes
                    initialValue: teacherUid,
                    decoration: InputDecoration(
                      labelText: 'Teacher',
                      helperText: subject == null ? 'Choose a subject first' : 'Teachers of $subject',
                    ),
                    items: [for (final t in teachers) DropdownMenuItem(value: t.teacherUid, child: Text(t.teacherName))],
                    onChanged: busy || subject == null ? null : (v) => setD(() => teacherUid = v),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(error!, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: busy ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(
                onPressed: busy ? null : save,
                child: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _delete(List<Period> periods, int index) async {
    final p = periods[index];
    final next = [...periods]..removeAt(index);
    try {
      await TimetableService.saveDay(_schoolId, _classId!, _day, next);
      ActivityLog.log('Updated timetable', detail: '${TimetableService.labelFor(_classId!)} · $_day · removed ${p.start} ${p.subject}');
      if (mounted) _demo(context, 'Removed ${p.subject} at ${p.start} on $_day');
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final classId = _classId;
    final info = _info;
    return ListView(
      padding: _pad,
      children: [
        const _Title('Timetable', sub: 'The class in-charge sets the timetable. Students of the class see it straight away.'),
        if (_classes.isEmpty)
          const _Card(child: Text('You are not linked to a class yet. Please ask your school admin.'))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in _classes)
                ChoiceChip(
                  avatar: _inCharge.contains(c) ? const Icon(Icons.verified_user_rounded, size: 18) : null,
                  label: Text(_inCharge.contains(c) ? '${TimetableService.labelFor(c)} · in-charge' : TimetableService.labelFor(c)),
                  selected: c == classId,
                  onSelected: (_) => _open(c),
                ),
            ],
          ),
        const SizedBox(height: 12),
        if (classId != null && info == null) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
        if (classId != null && info != null) ...[
          _Card(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(_canEdit ? Icons.edit_calendar_rounded : Icons.lock_rounded, color: AppColors.navy),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _canEdit
                        ? 'You are the class in-charge of ${TimetableService.labelFor(classId)}. You can edit this timetable.'
                        : 'View only. ${info.classTeacherName.isEmpty ? 'The class in-charge' : info.classTeacherName} (class in-charge) edits the ${TimetableService.labelFor(classId)} timetable.',
                    style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.navy),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          StreamBuilder<Map<String, List<Period>>>(
            stream: TimetableService.watch(_schoolId, classId),
            builder: (context, snap) {
              if (snap.hasError) return _Card(child: Text(AuthService.friendly(snap.error!)));
              if (!snap.hasData) return const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
              final week = snap.data!;
              final periods = week[_day] ?? const <Period>[];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final d in TimetableService.days)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text('$d (${week[d]?.length ?? 0})'),
                              selected: d == _day,
                              onSelected: (_) => setState(() => _day = d),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (periods.isEmpty)
                    _Card(child: Text('No periods on $_day yet.', style: const TextStyle(color: AppColors.muted))),
                  for (var i = 0; i < periods.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _Card(
                        delayMs: i * 40,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 104,
                              child: Text('${periods[i].start} – ${periods[i].end}',
                                  style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700)),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(periods[i].subject, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                                  Text(periods[i].teacherName, style: const TextStyle(color: AppColors.muted)),
                                ],
                              ),
                            ),
                            if (_canEdit) ...[
                              IconButton(
                                tooltip: 'Edit',
                                icon: const Icon(Icons.edit_rounded, color: AppColors.navy),
                                onPressed: () => _editPeriod(periods, index: i),
                              ),
                              IconButton(
                                tooltip: 'Remove',
                                icon: const Icon(Icons.delete_rounded, color: AppColors.danger),
                                onPressed: () => _delete(periods, i),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  if (_canEdit) ...[
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        onPressed: () => _editPeriod(periods),
                        icon: const Icon(Icons.add_rounded),
                        label: Text('Add period on $_day'),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------ 6. MESSAGE PARENTS

class _MessageParentsPage extends StatefulWidget {
  const _MessageParentsPage();

  @override
  State<_MessageParentsPage> createState() => _MessageParentsPageState();
}

class _MessageParentsPageState extends State<_MessageParentsPage> {
  String get _schoolId => AuthService.profile!.schoolId!;
  late final Stream<List<ChatThread>> _threads = ChatService.watchTeacherThreads(_schoolId);

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: _pad,
      children: [
        const _Title('Messages', sub: 'Talk with your students and their parents. Parents see every message in their child\'s conversation.'),
        ChatInbox(
          schoolId: _schoolId,
          threads: _threads,
          contacts: () => ChatService.teacherContacts(_schoolId),
          titleOf: (t) => '${t.studentName} and parent · ${TimetableService.labelFor(t.classId)}',
          emptyText: 'No conversations yet. Tap "New message" to write to a student and their parent.',
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ 8. LEAVE REQUESTS

/// Leave requests for the class this teacher is in charge of: approve or reject.
class _LeaveRequestsPage extends StatefulWidget {
  const _LeaveRequestsPage();

  @override
  State<_LeaveRequestsPage> createState() => _LeaveRequestsPageState();
}

class _LeaveRequestsPageState extends State<_LeaveRequestsPage> {
  String get _schoolId => AuthService.profile!.schoolId!;
  late final Future<List<String>> _inCharge = TimetableService.teacherInfo().then((t) => t.inCharge);
  String? _picked;
  Stream<List<LeaveRequest>>? _requests;

  Future<void> _decide(LeaveRequest r, bool approve) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(approve ? 'Approve leave?' : 'Reject leave?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${r.studentName}: ${r.from == r.to ? r.from : '${r.from} to ${r.to}'}'),
            const SizedBox(height: 8),
            TextField(controller: note, maxLength: 300, decoration: const InputDecoration(labelText: 'Note to the parent (optional)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: approve ? null : FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(approve ? 'Approve' : 'Reject'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await LeaveService.decide(_schoolId, r, approve: approve, note: note.text);
      ActivityLog.log(approve ? 'Approved leave' : 'Rejected leave', detail: '${r.studentName} · ${r.from} to ${r.to}');
      if (mounted) _demo(context, approve ? 'Leave approved for ${r.studentName}' : 'Leave rejected for ${r.studentName}');
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<String>>(
      future: _inCharge,
      builder: (context, c) {
        final mine = c.data ?? const <String>[];
        final classId = _picked ?? (mine.isEmpty ? '' : mine.first);
        if (classId.isNotEmpty) _requests ??= LeaveService.watchForClass(_schoolId, classId);
        return ListView(
          padding: _pad,
          children: [
            _Title('Leave requests', sub: classId.isEmpty ? 'For your class' : 'For ${TimetableService.labelFor(classId)}'),
            if (mine.length > 1) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final x in mine)
                    ChoiceChip(
                      label: Text(TimetableService.labelFor(x)),
                      selected: x == classId,
                      onSelected: (_) => setState(() {
                        _picked = x;
                        _requests = LeaveService.watchForClass(_schoolId, x);
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            if (c.hasError) _Card(child: Text('Could not load: ${AuthService.friendly(c.error!)}')),
            if (c.connectionState != ConnectionState.done) const LinearProgressIndicator(minHeight: 2),
            if (c.connectionState == ConnectionState.done && !c.hasError && classId.isEmpty)
              const _Card(child: Text('Leave requests go to the class teacher. You are not the class teacher of any class.')),
            if (classId.isNotEmpty)
              StreamBuilder<List<LeaveRequest>>(
                stream: _requests,
                builder: (context, snap) {
                  if (snap.hasError) return _Card(child: Text('Could not load requests: ${AuthService.friendly(snap.error!)}'));
                  if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
                  // Pending first, then the rest, newest first within each.
                  final list = [...snap.data!]..sort((a, b) {
                      final pa = a.status == LeaveService.pending ? 0 : 1, pb = b.status == LeaveService.pending ? 0 : 1;
                      return pa != pb ? pa.compareTo(pb) : (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0));
                    });
                  if (list.isEmpty) return const _Card(child: Text('No leave requests yet.'));
                  return Column(
                    children: [
                      for (final r in list)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _Card(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(r.studentName, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                                    ),
                                    Chip(label: Text(r.status[0].toUpperCase() + r.status.substring(1))),
                                  ],
                                ),
                                Text(r.from == r.to ? r.from : '${r.from} to ${r.to} (${r.days} days)',
                                    style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(r.reason, style: const TextStyle(color: AppColors.muted)),
                                Text('From ${r.parentName}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                                if (r.teacherNote.isNotEmpty)
                                  Text('Your note: ${r.teacherNote}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                                if (r.status == LeaveService.pending)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: Wrap(
                                      spacing: 8,
                                      children: [
                                        OutlinedButton(onPressed: () => _decide(r, false), child: const Text('Reject')),
                                        FilledButton(onPressed: () => _decide(r, true), child: const Text('Approve')),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------ 9. MEETINGS

/// Free slots the teacher offers, and parents' meeting requests to confirm or decline.
class _MeetingsPage extends StatefulWidget {
  const _MeetingsPage();

  @override
  State<_MeetingsPage> createState() => _MeetingsPageState();
}

String _cap(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

class _MeetingsPageState extends State<_MeetingsPage> {
  String get _schoolId => AuthService.profile!.schoolId!;
  late final Stream<List<MeetingSlot>> _slots = MeetingService.watchMySlots(_schoolId);
  late final Stream<List<Meeting>> _meetings = MeetingService.watchTeacherMeetings(_schoolId);

  Future<void> _addSlot() async {
    final now = DateTime.now();
    DateTime? date = DateTime(now.year, now.month, now.day + 1);
    TimeOfDay time = const TimeOfDay(hour: 14, minute: 0);
    var minutes = 15;
    final place = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Add a free slot'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.event, size: 18),
                  label: Text('Date: ${MeetingService.dateKey(date!)}'),
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: date!,
                      firstDate: DateTime(now.year, now.month, now.day),
                      lastDate: now.add(const Duration(days: 90)),
                    );
                    if (d != null) setD(() => date = d);
                  },
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.schedule, size: 18),
                  label: Text('Time: ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}'),
                  onPressed: () async {
                    final t = await showTimePicker(context: ctx, initialTime: time);
                    if (t != null) setD(() => time = t);
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: minutes,
                  decoration: const InputDecoration(labelText: 'Length'),
                  items: [for (final m in const [10, 15, 20, 30, 45, 60]) DropdownMenuItem(value: m, child: Text('$m minutes'))],
                  onChanged: (v) => setD(() => minutes = v ?? minutes),
                ),
                TextField(controller: place, maxLength: 100, decoration: const InputDecoration(labelText: 'Place (e.g. Room 8B, or phone)')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add slot')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final hhmm = '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    try {
      await MeetingService.addSlot(_schoolId, date: date!, time: hhmm, minutes: minutes, place: place.text);
      ActivityLog.log('Added a meeting slot', detail: '${MeetingService.dateKey(date!)} $hhmm');
    } catch (e) {
      if (mounted) _demo(context, e is ArgumentError ? '${e.message}' : AuthService.friendly(e));
    }
  }

  Future<void> _decide(Meeting m, bool confirm) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(confirm ? 'Confirm meeting?' : 'Decline meeting?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${m.parentName} (parent of ${m.studentName}) · ${m.when}'),
            TextField(controller: note, maxLength: 300, decoration: const InputDecoration(labelText: 'Note to the parent (optional)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Back')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirm ? 'Confirm' : 'Decline')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await MeetingService.decide(_schoolId, m, confirm: confirm, note: note.text);
      ActivityLog.log(confirm ? 'Confirmed a meeting' : 'Declined a meeting', detail: '${m.studentName} · ${m.when}');
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  Future<void> _deleteSlot(MeetingSlot sl) async {
    try {
      await MeetingService.deleteSlot(_schoolId, sl.id);
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  Future<void> _cancel(Meeting m) async {
    try {
      await MeetingService.cancel(_schoolId, m);
      ActivityLog.log('Cancelled a meeting', detail: '${m.studentName} · ${m.when}');
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: _pad,
      children: [
        const _Title('Meetings', sub: 'Offer free times; parents book them and you confirm'),
        const Text('Requests', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.navy)),
        const SizedBox(height: 8),
        StreamBuilder<List<Meeting>>(
          stream: _meetings,
          builder: (context, snap) {
            if (snap.hasError) return _Card(child: Text('Could not load meetings: ${AuthService.friendly(snap.error!)}'));
            if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
            final list = [...snap.data!]..sort((a, b) {
                final pa = a.status == MeetingService.pending ? 0 : (a.active ? 1 : 2);
                final pb = b.status == MeetingService.pending ? 0 : (b.active ? 1 : 2);
                return pa != pb ? pa.compareTo(pb) : '${a.date}${a.time}'.compareTo('${b.date}${b.time}');
              });
            if (list.isEmpty) return const _Card(child: Text('No meeting requests yet.'));
            return Column(
              children: [
                for (final m in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text('${m.parentName} · parent of ${m.studentName}',
                                    style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                              ),
                              Chip(label: Text(_cap(m.status))),
                            ],
                          ),
                          Text(m.when, style: const TextStyle(fontWeight: FontWeight.w600)),
                          if (m.topic.isNotEmpty) Text('Topic: ${m.topic}', style: const TextStyle(color: AppColors.muted)),
                          if (m.active)
                            Align(
                              alignment: Alignment.centerRight,
                              child: Wrap(
                                spacing: 8,
                                children: [
                                  if (m.status == MeetingService.pending) ...[
                                    OutlinedButton(onPressed: () => _decide(m, false), child: const Text('Decline')),
                                    FilledButton(onPressed: () => _decide(m, true), child: const Text('Confirm')),
                                  ] else
                                    OutlinedButton(onPressed: () => _cancel(m), child: const Text('Cancel meeting')),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(child: Text('Your free slots', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.navy))),
            FilledButton.icon(onPressed: _addSlot, icon: const Icon(Icons.add, size: 18), label: const Text('Add slot')),
          ],
        ),
        const SizedBox(height: 8),
        StreamBuilder<List<MeetingSlot>>(
          stream: _slots,
          builder: (context, snap) {
            if (snap.hasError) return _Card(child: Text('Could not load slots: ${AuthService.friendly(snap.error!)}'));
            if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
            if (snap.data!.isEmpty) return const _Card(child: Text('No upcoming slots. Add times when parents can meet you.'));
            return Column(
              children: [
                for (final sl in snap.data!)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _Card(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      child: Row(
                        children: [
                          Expanded(child: Text(sl.when, style: const TextStyle(fontWeight: FontWeight.w600))),
                          Chip(label: Text(sl.booked ? 'Booked' : 'Free')),
                          if (!sl.booked)
                            IconButton(
                              tooltip: 'Remove slot',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _deleteSlot(sl),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ 7. STUDENT REVIEWS

class _StudentReviewsPage extends StatefulWidget {
  const _StudentReviewsPage();

  @override
  State<_StudentReviewsPage> createState() => _StudentReviewsPageState();
}

/// A student the teacher can review, with the subjects the teacher teaches that student's class.
typedef _Reviewable = ({String uid, String name, String rollNo, String classId, List<String> subjects});

Widget _stars(int n, {double size = 18}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [for (var i = 1; i <= 5; i++) Icon(i <= n ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: AppColors.gold)],
    );

class _StudentReviewsPageState extends State<_StudentReviewsPage> {
  String get _schoolId => AuthService.profile!.schoolId!;
  late final Stream<List<StudentReview>> _mine = ReviewService.watchMine(_schoolId);

  /// The students of every class the teacher teaches.
  Future<List<_Reviewable>> _students() async {
    final d = (await AuthService.db.collection('users').doc(AuthService.profile!.uid).get()).data() ?? {};
    final subjects = <String, List<String>>{};
    for (final t in (d['teaching'] as List<dynamic>? ?? const [])) {
      if (t is Map) (subjects['${t['classId']}'] ??= []).add('${t['subject']}');
    }
    for (final c in (await TimetableService.teacherInfo()).inCharge) {
      subjects.putIfAbsent(c, () => []);
    }
    final result = <_Reviewable>[];
    for (final classId in subjects.keys.toList()..sort()) {
      for (final s in await AttendanceService.students(_schoolId, classId)) {
        result.add((uid: s.uid, name: s.name, rollNo: s.rollNo, classId: classId, subjects: subjects[classId]!));
      }
    }
    return result;
  }

  /// Add (when [existing] is null) or edit a review.
  Future<void> _write({StudentReview? existing}) async {
    List<_Reviewable> students = const [];
    if (existing == null) {
      try {
        students = await _students();
      } catch (e) {
        if (mounted) _demo(context, AuthService.friendly(e));
        return;
      }
      if (!mounted) return;
      if (students.isEmpty) {
        _demo(context, 'No class is assigned to you yet. Please ask the school admin.');
        return;
      }
    }
    var student = existing == null ? students.first : null;
    var subject = existing?.subject ?? (student!.subjects.isEmpty ? 'General' : student.subjects.first);
    var category = existing?.category ?? ReviewService.categories.first;
    var rating = existing?.rating ?? 4;
    final text = TextEditingController(text: existing?.text ?? '');
    String? error;
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final subjects = student == null ? [subject] : (student!.subjects.isEmpty ? ['General'] : student!.subjects);
          return AlertDialog(
            title: Text(existing == null ? 'Write a review' : 'Edit review of ${existing.studentName}'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (existing == null)
                      DropdownButtonFormField<_Reviewable>(
                        initialValue: student,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Student'),
                        items: [
                          for (final s in students)
                            DropdownMenuItem(value: s, child: Text('${s.name} · ${TimetableService.labelFor(s.classId)}${s.rollNo.isEmpty ? '' : ' · roll ${s.rollNo}'}')),
                        ],
                        onChanged: (v) => setD(() {
                          student = v ?? student;
                          subject = student!.subjects.isEmpty ? 'General' : student!.subjects.first;
                        }),
                      ),
                    if (existing == null)
                      DropdownButtonFormField<String>(
                        key: ValueKey(student?.uid),
                        initialValue: subject,
                        decoration: const InputDecoration(labelText: 'Subject'),
                        items: [for (final x in subjects) DropdownMenuItem(value: x, child: Text(x))],
                        onChanged: (v) => setD(() => subject = v ?? subject),
                      ),
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      decoration: const InputDecoration(labelText: 'About'),
                      items: [for (final c in ReviewService.categories) DropdownMenuItem(value: c, child: Text(c))],
                      onChanged: (v) => setD(() => category = v ?? category),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Text('Rating  '),
                        for (var i = 1; i <= 5; i++)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(i <= rating ? Icons.star_rounded : Icons.star_outline_rounded, color: AppColors.gold),
                            onPressed: () => setD(() => rating = i),
                          ),
                      ],
                    ),
                    TextField(controller: text, maxLines: 4, maxLength: 1000, decoration: const InputDecoration(labelText: 'Review')),
                    if (error != null) Text(error!, style: const TextStyle(color: AppColors.danger)),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(
                onPressed: () {
                  if (text.text.trim().isEmpty) {
                    setD(() => error = 'Please write the review.');
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true) return;
    try {
      if (existing == null) {
        await ReviewService.add(
          schoolId: _schoolId,
          studentUid: student!.uid,
          studentName: student!.name,
          classId: student!.classId,
          subject: subject,
          category: category,
          rating: rating,
          text: text.text,
        );
        ActivityLog.log('Wrote a student review', detail: '${student!.name} · $category · $rating stars');
      } else {
        await ReviewService.edit(_schoolId, existing.id, category: category, rating: rating, text: text.text);
        ActivityLog.log('Edited a student review', detail: existing.studentName);
      }
      if (mounted) _demo(context, 'Review saved. The parents can see it now.');
    } catch (e) {
      if (mounted) _demo(context, e is ArgumentError ? '${e.message}' : AuthService.friendly(e));
    }
  }

  Future<void> _delete(StudentReview r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this review?'),
        content: Text('Your review of ${r.studentName} will be removed for the parents too.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ReviewService.delete(_schoolId, r.id);
      ActivityLog.log('Deleted a student review', detail: r.studentName);
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: _pad,
      children: [
        const _Title('Student reviews', sub: 'Write reviews of your students. Their parents see them.'),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(onPressed: () => _write(), icon: const Icon(Icons.rate_review_outlined, size: 18), label: const Text('Write a review')),
        ),
        const SizedBox(height: 12),
        StreamBuilder<List<StudentReview>>(
          stream: _mine,
          builder: (context, snap) {
            if (snap.hasError) return _Card(child: Text('Could not load reviews: ${AuthService.friendly(snap.error!)}'));
            if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
            if (snap.data!.isEmpty) return const _Card(child: Text('You have not written any reviews yet.'));
            return Column(
              children: [
                for (final r in snap.data!)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _Card(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${r.studentName} · ${TimetableService.labelFor(r.classId)}',
                                    style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                                Row(children: [_stars(r.rating), const SizedBox(width: 8), Text('${r.subject} · ${r.category}', style: const TextStyle(color: AppColors.muted))]),
                                const SizedBox(height: 4),
                                Text(r.text),
                              ],
                            ),
                          ),
                          IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => _write(existing: r)),
                          IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: () => _delete(r)),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// The signed-in teacher's most recent student review (for the home page).
class _LatestReview extends StatelessWidget {
  const _LatestReview({required this.onOpen});
  final void Function(int) onOpen;

  @override
  Widget build(BuildContext context) {
    final schoolId = AuthService.profile?.schoolId;
    return _Card(
      child: schoolId == null
          ? const Text('No reviews yet.', style: TextStyle(color: AppColors.muted))
          : StreamBuilder<List<StudentReview>>(
              stream: ReviewService.watchMine(schoolId),
              builder: (context, snap) {
                final r = snap.data?.firstOrNull;
                if (r == null) {
                  return Row(
                    children: [
                      const Expanded(child: Text('You have not written any reviews yet.', style: TextStyle(color: AppColors.muted))),
                      TextButton(onPressed: () => onOpen(6), child: const Text('Write one')),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.studentName, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                    _stars(r.rating),
                    const SizedBox(height: 6),
                    Text('"${r.text}"', maxLines: 3, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    TextButton(onPressed: () => onOpen(6), child: const Text('See all reviews')),
                  ],
                );
              },
            ),
    );
  }
}

// ------------------------------------------------------------ TEACHER HOME EXTRAS

/// Everything shown below the stats on the teacher Home. [onOpen] jumps to a section.
List<Widget> _teacherExtras(BuildContext context, void Function(int) onOpen) {
  return [
    const SizedBox(height: 20),
    const _Title('Quick actions', sub: 'Tap to open'),
    GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: MediaQuery.sizeOf(context).width >= 800 ? 4 : 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 2.6,
      children: [
        _quick(Icons.how_to_reg_rounded, 'Take attendance', const Color(0xFF16A34A), () => onOpen(1)),
        _quick(Icons.menu_book_rounded, 'Post homework', const Color(0xFFF97316), () => onOpen(2)),
        _quick(Icons.edit_note_rounded, 'Enter marks', const Color(0xFF7C3AED), () => onOpen(3)),
        _quick(Icons.chat_bubble_outline_rounded, 'Messages', const Color(0xFFDB2777), () => onOpen(5)),
      ],
    ),

    const SizedBox(height: 20),
    const _Title('To do today'),
    _TodayTodo(onOpen: onOpen),

    const SizedBox(height: 20),
    const _Title('Class performance', sub: 'Marks in your latest test'),
    const _ClassPerformance(),

    const SizedBox(height: 20),
    const _Title('Upcoming', sub: 'Tests and events'),
    _Upcoming(onOpen: onOpen),

    const SizedBox(height: 20),
    const _Title('Your latest review', sub: 'What you last wrote about a student'),
    _LatestReview(onOpen: onOpen),
  ];
}

Widget _quick(IconData icon, String label, Color color, VoidCallback onTap) => RiseIn(
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                CircleAvatar(radius: 18, backgroundColor: color.withValues(alpha: 0.15), child: Icon(icon, color: color, size: 18)),
                const SizedBox(width: 10),
                Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy))),
              ],
            ),
          ),
        ),
      ),
    );

Widget _todo(IconData icon, String title, String sub, VoidCallback onTap) => InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, color: AppColors.teal),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ],
      ),
    );

String _initial() {
  final n = (AuthService.profile?.name ?? '').trim();
  return n.isEmpty ? 'T' : n.substring(0, 1).toUpperCase();
}

/// Greeting with the signed-in teacher's name, subject and the class they are in charge of.
class _TeacherHeader extends StatelessWidget {
  const _TeacherHeader();

  @override
  Widget build(BuildContext context) {
    final h = DateTime.now().hour;
    final greeting = h < 12 ? 'Good morning,' : (h < 17 ? 'Good afternoon,' : 'Good evening,');
    final name = (AuthService.profile?.name ?? '').trim();
    return FutureBuilder<TeacherInfo>(
      future: TimetableService.teacherInfo(),
      builder: (context, snap) {
        final t = snap.data;
        final line = t == null
            ? ''
            : [
                if (t.subject.isNotEmpty) t.subject,
                if (t.inCharge.isNotEmpty) 'Class in-charge · ${t.inCharge.map(TimetableService.labelFor).join(', ')}',
                if (t.classes.isNotEmpty) 'Teaches ${t.classes.map(TimetableService.labelFor).join(', ')}',
              ].join('  ·  ');
        return Row(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: AppColors.gold,
              child: Text(_initial(), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(greeting, style: const TextStyle(color: Colors.white70, fontSize: 14)),
                  Text(name.isEmpty ? 'Teacher' : name, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(line, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The teacher's next period today, across all their classes, from the live timetables.
class _NextClass extends StatelessWidget {
  const _NextClass({required this.style});
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final p = AuthService.profile;
    if (p?.schoolId == null) return Text('—', style: style);
    return FutureBuilder<({String time, String where})?>(
      future: TimetableService.nextFor(p!.schoolId!, p.uid),
      builder: (context, snap) {
        final n = snap.data;
        if (snap.connectionState != ConnectionState.done) return Text('…', style: style);
        if (n == null) return Text('None', style: style);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(n.time, style: style),
            Text(n.where, style: const TextStyle(fontSize: 11, color: AppColors.muted), overflow: TextOverflow.ellipsis),
          ],
        );
      },
    );
  }
}

/// "present/total" for the teacher's own class today, or a note if attendance is not taken / not in-charge.
class _TodayAttendance extends StatelessWidget {
  const _TodayAttendance({required this.style});
  final TextStyle style;

  Future<String> _load() async {
    final schoolId = AuthService.profile?.schoolId;
    if (schoolId == null) return '—';
    final t = await TimetableService.teacherInfo();
    if (t.inCharge.isEmpty) return '—';
    var present = 0, total = 0, taken = 0;
    for (final c in t.inCharge) {
      final students = await AttendanceService.students(schoolId, c);
      final saved = await AttendanceService.load(schoolId, c, DateTime.now());
      total += students.length;
      if (saved == null) continue;
      taken++;
      present += students.where((s) => saved[s.uid] != false).length;
    }
    if (taken == 0) return 'Not taken';
    return '$present/$total';
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
        future: _load(),
        builder: (context, snap) => Text(snap.data ?? '…', style: style),
      );
}

// ------------------------------------------------------------ EVENTS & EXAMS

/// Upcoming items for the teacher's classes and the whole school.
Stream<List<SchoolEvent>> _myEvents(Future<List<String>> classes) async* {
  final schoolId = AuthService.profile?.schoolId;
  if (schoolId == null) {
    yield const <SchoolEvent>[];
    return;
  }
  final mine = (await classes).toSet();
  yield* EventService.watchAll(schoolId).map((l) => [
        for (final e in l)
          if (e.audience == EventService.wholeSchool || mine.contains(e.audience) || e.createdBy == AuthService.profile?.uid) e
      ]);
}

class _EventsPage extends StatefulWidget {
  const _EventsPage();

  @override
  State<_EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<_EventsPage> {
  final _info = TimetableService.teacherInfo();
  late final _stream = _myEvents(_info.then((i) => i.classes));

  Future<void> _add() async {
    final schoolId = AuthService.profile?.schoolId;
    if (schoolId == null) return;
    final info = await _info;
    if (!mounted) return;
    await showAddEventDialog(context, schoolId: schoolId, audiences: info.classes, subject: info.subject);
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: _pad,
        children: [
          const _Title('Events & exams', sub: 'Upcoming tests and school events. Parents of the class are alerted when you add one.'),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add_rounded), label: const Text('Add exam or event')),
          ),
          const SizedBox(height: 12),
          EventList(
            stream: _stream,
            schoolId: AuthService.profile?.schoolId,
            canDelete: (e) => e.createdBy == AuthService.profile?.uid,
            emptyText: 'Nothing planned yet. Add a test for your class.',
          ),
        ],
      );
}

/// Home card: the next few items, with a button to the planner.
class _Upcoming extends StatefulWidget {
  const _Upcoming({required this.onOpen});
  final void Function(int) onOpen;

  @override
  State<_Upcoming> createState() => _UpcomingState();
}

class _UpcomingState extends State<_Upcoming> {
  late final _stream = _myEvents(TimetableService.teacherInfo().then((i) => i.classes));

  @override
  Widget build(BuildContext context) => StreamBuilder<List<SchoolEvent>>(
        stream: _stream,
        builder: (context, snap) {
          final list = (snap.data ?? const <SchoolEvent>[]).take(3).toList();
          return _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (snap.hasError) Text('Could not load: ${snap.error}', style: const TextStyle(color: Colors.red)),
                if (!snap.hasError && list.isEmpty)
                  const Text('Nothing planned yet.', style: TextStyle(color: AppColors.muted)),
                for (final e in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: Colors.white,
                          child: Icon(e.isExam ? Icons.event_note_rounded : Icons.celebration_rounded, color: const Color(0xFF4F46E5)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e.title, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                              Text('${shortDate(e.date)}${e.time.isEmpty ? '' : ' · ${e.time}'} · ${audienceLabel(e.audience)}',
                                  style: const TextStyle(color: AppColors.muted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(onPressed: () => widget.onOpen(10), child: const Text('Open planner')),
                ),
              ],
            ),
          );
        },
      );
}

// ------------------------------------------------------------ MY CLASSES

/// The classes the teacher teaches, with each class's student list. Tap a student to see their profile.
class _ClassListPage extends StatefulWidget {
  const _ClassListPage();

  @override
  State<_ClassListPage> createState() => _ClassListPageState();
}

class _ClassListPageState extends State<_ClassListPage> {
  final _info = TimetableService.teacherInfo();
  String? _classId;
  Future<List<ClassStudent>>? _students;

  String get _schoolId => AuthService.profile?.schoolId ?? '';

  Stream<Map<String, int>>? _focus;

  void _pick(String classId) => setState(() {
        _classId = classId;
        _students = AttendanceService.students(_schoolId, classId);
        _focus = FocusService.watchClassMinutes(_schoolId, classId, FocusService.weekStart());
      });

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _info,
        builder: (context, snap) {
          if (snap.hasError) return Padding(padding: _pad, child: Text('Could not load: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final info = snap.data!;
          final classes = {...info.classes, ...info.inCharge}.toList()..sort();
          if (_classId == null && classes.isNotEmpty) {
            _classId = info.inChargeOf.isNotEmpty ? info.inChargeOf : classes.first;
            _students = AttendanceService.students(_schoolId, _classId!);
            _focus = FocusService.watchClassMinutes(_schoolId, _classId!, FocusService.weekStart());
          }
          return ListView(
            padding: _pad,
            children: [
              const _Title('My classes', sub: 'Students in the classes you teach, with their focus time this week. Tap a student to see their profile.'),
              if (classes.isEmpty) const _Card(child: Text('No classes are assigned to you yet. Please ask the school admin.')),
              if (classes.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in classes)
                      ChoiceChip(
                        label: Text('${TimetableService.labelFor(c)}${info.inCharge.contains(c) ? ' (in-charge)' : ''}'),
                        selected: c == _classId,
                        onSelected: (_) => _pick(c),
                      ),
                  ],
                ),
              const SizedBox(height: 12),
              if (_students != null)
                FutureBuilder<List<ClassStudent>>(
                  future: _students,
                  builder: (context, s) {
                    if (s.hasError) return _Card(child: Text('Could not load the class: ${s.error}'));
                    if (!s.hasData) return const LinearProgressIndicator(minHeight: 2);
                    final list = s.data!;
                    if (list.isEmpty) return const _Card(child: Text('No students in this class yet.'));
                    return StreamBuilder<Map<String, int>>(
                      stream: _focus,
                      builder: (context, f) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                        Text('${list.length} students', style: const TextStyle(color: AppColors.muted)),
                        const SizedBox(height: 8),
                        for (final st in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _Card(
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.teal.withValues(alpha: 0.12),
                                  child: Text(st.rollNo.isEmpty ? '–' : st.rollNo,
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.teal)),
                                ),
                                title: Text(st.name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                                subtitle: Text(
                                  f.hasError ? 'Focus time not available' : 'Focus this week: ${f.data?[st.uid] ?? 0} min',
                                  style: const TextStyle(color: AppColors.muted),
                                ),
                                trailing: const Icon(Icons.chevron_right_rounded),
                                onTap: () => _showStudent(context, st, info.inCharge.contains(_classId)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          );
        },
      );

  void _showStudent(BuildContext context, ClassStudent st, bool inCharge) {
    final schoolId = _schoolId;
    final profile = AuthService.db.collection('users').doc(st.uid).get();
    final month = inCharge ? AttendanceService.studentMonth(schoolId, st.uid, DateTime.now()) : null;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (d) => FutureBuilder(
        future: profile,
        builder: (d, p) {
          final m = p.data?.data() ?? const <String, dynamic>{};
          String v(String k) => '${m[k] ?? ''}'.trim();
          Widget row(String a, String b) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  SizedBox(width: 130, child: Text(a, style: const TextStyle(color: AppColors.muted))),
                  Expanded(child: Text(b.isEmpty ? 'Not set' : b, style: const TextStyle(fontWeight: FontWeight.w600))),
                ]),
              );
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(st.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.navy)),
                const SizedBox(height: 8),
                if (p.hasError) Text('Could not load the profile: ${p.error}', style: const TextStyle(color: Colors.red)),
                if (!p.hasData && !p.hasError) const LinearProgressIndicator(minHeight: 2),
                row('Class', TimetableService.labelFor(_classId ?? '')),
                row('Roll number', st.rollNo),
                if (p.hasData) ...[
                  row('Age', v('age') == 'null' ? '' : v('age')),
                  row('Blood group', v('bloodGroup')),
                  row('Parent', v('parentName')),
                  row('Parent mobile', AuthService.shownId(v('parentEmail'))),
                  row('Parent app', v('parentUid').isEmpty ? 'Not linked yet' : 'Linked'),
                ],
                if (month != null)
                  FutureBuilder<Map<int, String>>(
                    future: month,
                    builder: (d, a) {
                      final days = a.data ?? const <int, String>{};
                      final marked = days.values.where((s) => s == 'Present' || s == 'Absent' || s == 'Leave').length;
                      final present = days.values.where((s) => s == 'Present').length;
                      return row('This month', marked == 0 ? 'No attendance yet' : '$present of $marked days present');
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------ BUS TRIP

/// For the teacher/staff the admin set as a bus's attendant: start a trip to share live location with parents.
/// On the web the page must stay open while the trip runs.
class _BusTripPage extends StatefulWidget {
  const _BusTripPage();

  @override
  State<_BusTripPage> createState() => _BusTripPageState();
}

class _BusTripPageState extends State<_BusTripPage> {
  String get _schoolId => AuthService.profile?.schoolId ?? '';
  late final _buses = BusService.watchMine(_schoolId);
  StreamSubscription<Position>? _trip;
  String? _tripBus;
  final _locs = <String, Stream<BusLocation?>>{};
  String? _error;

  Future<void> _start(Bus b) async {
    setState(() => _error = null);
    final problem = await BusService.askPermission();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    await _trip?.cancel();
    setState(() {
      _tripBus = b.id;
      _trip = BusService.startTrip(_schoolId, b.id, onError: (e) {
        if (mounted) setState(() => _error = 'Location could not be sent: $e');
      });
    });
    ActivityLog.log('Started bus trip', detail: b.number);
  }

  Future<void> _stop() async {
    final id = _tripBus;
    await _trip?.cancel();
    setState(() {
      _trip = null;
      _tripBus = null;
    });
    if (id != null) {
      try {
        await BusService.stopTrip(_schoolId, id);
      } catch (e) {
        if (mounted) setState(() => _error = 'Could not stop: $e');
      }
    }
  }

  @override
  void dispose() {
    final id = _tripBus;
    _trip?.cancel();
    if (id != null) BusService.stopTrip(_schoolId, id).catchError((_) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Bus>>(
        stream: _buses,
        builder: (context, snap) => ListView(
          padding: _pad,
          children: [
            const _Title('Bus trip', sub: 'Share the bus location with parents while you ride. Keep this page open during the trip.'),
            if (snap.hasError) _Card(child: Text('Could not load: ${snap.error}')),
            if (!snap.hasData && !snap.hasError) const LinearProgressIndicator(minHeight: 2),
            if (snap.hasData && snap.data!.isEmpty)
              const _Card(child: Text('You are not set as the attendant of any bus. The school admin sets this under Buses.')),
            if (_error != null)
              Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_error!, style: const TextStyle(color: Colors.red))),
            for (final b in snap.data ?? const <Bus>[])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const Icon(Icons.directions_bus_rounded, color: AppColors.teal, size: 28),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text('${b.number}${b.route.isEmpty ? '' : ' · ${b.route}'}',
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.navy)),
                        ),
                        if (_tripBus == b.id)
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                            onPressed: _stop,
                            icon: const Icon(Icons.stop_rounded),
                            label: const Text('End trip'),
                          )
                        else
                          FilledButton.icon(
                            onPressed: _tripBus == null ? () => _start(b) : null,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Start trip'),
                          ),
                      ]),
                      Text('${b.studentUids.length} students${b.driverName.isEmpty ? '' : ' · Driver ${b.driverName}'}',
                          style: const TextStyle(color: AppColors.muted)),
                      const SizedBox(height: 10),
                      StreamBuilder<BusLocation?>(
                        stream: _locs[b.id] ??= BusService.watchLocation(_schoolId, b.id),
                        builder: (context, l) {
                          final loc = l.data;
                          if (loc == null || !loc.lat.isFinite || (loc.lat == 0 && loc.lng == 0)) {
                            return Text(_tripBus == b.id ? 'Waiting for the first location…' : 'No location shared yet.',
                                style: const TextStyle(color: AppColors.muted));
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${loc.active ? 'Sharing live' : 'Trip ended'} · last update ${agoText(loc.updatedAt)}',
                                  style: TextStyle(color: loc.active ? AppColors.teal : AppColors.muted, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 8),
                              BusMap(location: loc, height: 240),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
}

// ------------------------------------------------------------ ONLINE TESTS

/// Multiple-choice tests for a class. Students answer once; scores are worked out from the answer key.
class _QuizzesPage extends StatefulWidget {
  const _QuizzesPage();

  @override
  State<_QuizzesPage> createState() => _QuizzesPageState();
}

class _QuizzesPageState extends State<_QuizzesPage> {
  final _schoolId = AuthService.profile?.schoolId;
  final _info = TimetableService.teacherInfo();
  late final _stream = _schoolId == null ? null : QuizService.watchMine(_schoolId!);

  Future<void> _new() async {
    final info = await _info;
    if (!mounted || _schoolId == null) return;
    if (info.classes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You have no class yet. Ask the school office to add you to one.')));
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _NewQuizDialog(schoolId: _schoolId!, classes: info.classes, subject: info.subject),
    );
    if (saved == true && mounted) {
      ActivityLog.log('Created an online test');
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Test posted to the class')));
    }
  }

  Future<void> _delete(Quiz q) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this test?'),
        content: Text('"${q.title}" and all the answers sent for it will be removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || _schoolId == null) return;
    try {
      await QuizService.delete(_schoolId!, q);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not delete: $e')));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: _pad,
        children: [
          const _Title('Online tests', sub: 'Multiple-choice tests for your class. Marked automatically when students submit.'),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(onPressed: _new, icon: const Icon(Icons.add_rounded), label: const Text('New test')),
          ),
          const SizedBox(height: 12),
          if (_stream == null)
            const Text('Your school is not set.', style: TextStyle(color: AppColors.muted))
          else
            StreamBuilder<List<Quiz>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) return Text('Could not load: ${snap.error}', style: const TextStyle(color: Colors.red));
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                if (snap.data!.isEmpty) return const Text('No tests yet. Create one for your class.', style: TextStyle(color: AppColors.muted));
                return Column(children: [for (final q in snap.data!) _QuizCard(schoolId: _schoolId!, quiz: q, onDelete: () => _delete(q))]);
              },
            ),
        ],
      );
}

class _QuizCard extends StatefulWidget {
  const _QuizCard({required this.schoolId, required this.quiz, required this.onDelete});
  final String schoolId;
  final Quiz quiz;
  final VoidCallback onDelete;

  @override
  State<_QuizCard> createState() => _QuizCardState();
}

class _QuizCardState extends State<_QuizCard> {
  late final _subs = QuizService.watchSubmissions(widget.schoolId, widget.quiz);
  late final _key = QuizService.key(widget.schoolId, widget.quiz.id);
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final q = widget.quiz;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.quiz_outlined, color: Color(0xFF7C3AED)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(q.title, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                      Text('${TimetableService.labelFor(q.classId)} · ${q.subject} · ${q.questions.length} questions',
                          style: const TextStyle(color: AppColors.muted)),
                    ],
                  ),
                ),
                IconButton(tooltip: 'Delete', onPressed: widget.onDelete, icon: const Icon(Icons.delete_outline)),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Students see their score and the right answers after submitting'),
              value: q.resultsOpen,
              onChanged: (v) => QuizService.setResultsOpen(widget.schoolId, q.id, v),
            ),
            StreamBuilder<List<QuizSubmission>>(
              stream: _subs,
              builder: (context, snap) {
                if (snap.hasError) return Text('Could not load answers: ${snap.error}', style: const TextStyle(color: Colors.red));
                final subs = snap.data ?? const <QuizSubmission>[];
                return FutureBuilder<List<int>?>(
                  future: _key,
                  builder: (context, k) {
                    final key = k.data;
                    final scores = key == null ? const <int>[] : [for (final s in subs) QuizService.score(s.answers, key)];
                    final avg = scores.isEmpty ? null : scores.reduce((a, b) => a + b) / scores.length;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: () => setState(() => _open = !_open),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${subs.length} submitted${avg == null ? '' : ' · average ${avg.toStringAsFixed(1)} / ${q.questions.length}'}',
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                Text(_open ? 'Hide scores' : 'See scores', style: const TextStyle(color: Color(0xFF4F46E5))),
                                Icon(_open ? Icons.expand_less : Icons.expand_more, color: const Color(0xFF4F46E5)),
                              ],
                            ),
                          ),
                        ),
                        if (_open && subs.isEmpty) const Text('No one has submitted yet.', style: TextStyle(color: AppColors.muted)),
                        if (_open)
                          for (var i = 0; i < subs.length; i++)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: Colors.white,
                                child: Text(subs[i].studentName.isEmpty ? '?' : subs[i].studentName[0].toUpperCase()),
                              ),
                              title: Text(subs[i].studentName),
                              trailing: Text(key == null ? '-' : '${scores[i]} / ${q.questions.length}',
                                  style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                            ),
                      ],
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _QuestionDraft {
  final text = TextEditingController();
  final options = [TextEditingController(), TextEditingController()];
  int right = 0;

  void dispose() {
    text.dispose();
    for (final o in options) {
      o.dispose();
    }
  }
}

class _NewQuizDialog extends StatefulWidget {
  const _NewQuizDialog({required this.schoolId, required this.classes, required this.subject});
  final String schoolId;
  final List<String> classes;
  final String subject;

  @override
  State<_NewQuizDialog> createState() => _NewQuizDialogState();
}

class _NewQuizDialogState extends State<_NewQuizDialog> {
  late String _class = widget.classes.first;
  late final _subject = TextEditingController(text: widget.subject);
  final _title = TextEditingController();
  final _questions = [_QuestionDraft()];
  bool _resultsOpen = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _subject.dispose();
    _title.dispose();
    for (final q in _questions) {
      q.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) return setState(() => _error = 'Give the test a title.');
    final questions = <QuizQuestion>[];
    final answers = <int>[];
    for (var i = 0; i < _questions.length; i++) {
      final d = _questions[i];
      final opts = [for (final o in d.options) o.text.trim()];
      if (d.text.text.trim().isEmpty || opts.any((o) => o.isEmpty)) {
        return setState(() => _error = 'Question ${i + 1}: fill in the question and every option.');
      }
      questions.add(QuizQuestion(d.text.text.trim(), opts));
      answers.add(d.right);
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await QuizService.create(widget.schoolId,
          classId: _class,
          subject: _subject.text.trim(),
          title: title,
          questions: questions,
          answers: answers,
          resultsOpen: _resultsOpen);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() {
        _saving = false;
        _error = 'Could not save: $e';
      });
    }
  }

  Widget _questionEditor(int i) {
    final d = _questions[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: _pinkEdge), borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Question ${i + 1}', style: const TextStyle(fontWeight: FontWeight.w800)),
              const Spacer(),
              if (_questions.length > 1)
                IconButton(
                  tooltip: 'Remove question',
                  onPressed: () => setState(() => _questions.removeAt(i).dispose()),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          TextField(controller: d.text, maxLength: 300, decoration: const InputDecoration(labelText: 'Question')),
          const Text('Tick the right answer', style: TextStyle(color: AppColors.muted, fontSize: 12)),
          RadioGroup<int>(
            groupValue: d.right,
            onChanged: (v) => setState(() => d.right = v ?? 0),
            child: Column(
              children: [
                for (var o = 0; o < d.options.length; o++)
                  Row(
                    children: [
                      Radio<int>(value: o),
                      Expanded(
                        child: TextField(
                          controller: d.options[o],
                          maxLength: 150,
                          decoration: InputDecoration(labelText: 'Option ${String.fromCharCode(65 + o)}', counterText: ''),
                        ),
                      ),
                      if (d.options.length > 2)
                        IconButton(
                          tooltip: 'Remove option',
                          onPressed: () => setState(() {
                            d.options.removeAt(o).dispose();
                            if (d.right >= d.options.length) d.right = 0;
                          }),
                          icon: const Icon(Icons.remove_circle_outline, size: 20),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          if (d.options.length < 4)
            TextButton.icon(
              onPressed: () => setState(() => d.options.add(TextEditingController())),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add option'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('New online test'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _class,
                  decoration: const InputDecoration(labelText: 'Class'),
                  items: [for (final c in widget.classes) DropdownMenuItem(value: c, child: Text(TimetableService.labelFor(c)))],
                  onChanged: (v) => setState(() => _class = v ?? _class),
                ),
                TextField(controller: _subject, maxLength: 100, decoration: const InputDecoration(labelText: 'Subject')),
                TextField(controller: _title, maxLength: 120, decoration: const InputDecoration(labelText: 'Title, e.g. Fractions quiz')),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show students their score right after they submit'),
                  subtitle: const Text('Turn off to show results later'),
                  value: _resultsOpen,
                  onChanged: (v) => setState(() => _resultsOpen = v),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < _questions.length; i++) _questionEditor(i),
                if (_questions.length < QuizService.maxQuestions)
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _questions.add(_QuestionDraft())),
                    icon: const Icon(Icons.add),
                    label: const Text('Add question'),
                  ),
                if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: Colors.red))),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Posting...' : 'Post test')),
        ],
      );
}

// ------------------------------------------------------------ FEEDBACK FROM STUDENTS

/// Students' reviews of this teacher, shown only after the school admin approves them, and without names.
class _FeedbackPage extends StatefulWidget {
  const _FeedbackPage();

  @override
  State<_FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<_FeedbackPage> {
  final _schoolId = AuthService.profile?.schoolId;
  late final _stream = _schoolId == null ? null : TeacherReviewService.watchFeedback(_schoolId!);

  @override
  Widget build(BuildContext context) => ListView(
        padding: _pad,
        children: [
          const _Title('Feedback from students', sub: 'Approved by the school. Students stay anonymous.'),
          if (_stream == null)
            const Text('Your school is not set.', style: TextStyle(color: AppColors.muted))
          else
            StreamBuilder<List<TeacherFeedback>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) return Text('Could not load: ${snap.error}', style: const TextStyle(color: Colors.red));
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final list = snap.data!;
                if (list.isEmpty) return const Text('No feedback yet.', style: TextStyle(color: AppColors.muted));
                final avg = list.fold<int>(0, (a, f) => a + f.rating) / list.length;
                return Column(
                  children: [
                    _Card(
                      child: Row(
                        children: [
                          const Icon(Icons.star_rounded, color: AppColors.gold, size: 40),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${avg.toStringAsFixed(1)} out of 5',
                                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.navy)),
                              Text('From ${list.length} student review${list.length == 1 ? '' : 's'}', style: const TextStyle(color: AppColors.muted)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final f in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _Card(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  _stars(f.rating),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(f.subject, style: const TextStyle(color: AppColors.muted))),
                                  if (f.at != null) Text(shortDate(EventService.dateKey(f.at!)), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                                ],
                              ),
                              if (f.text.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text('"${f.text}"'),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      );
}

// ------------------------------------------------------------ MY LEAVE (the teacher's own leave, approved by the admin)

class _MyLeavePage extends StatefulWidget {
  const _MyLeavePage();

  @override
  State<_MyLeavePage> createState() => _MyLeavePageState();
}

class _MyLeavePageState extends State<_MyLeavePage> {
  final _school = AuthService.profile!.schoolId!;
  late final _mine = StaffService.watchMyLeave(_school);
  final _reason = TextEditingController();
  DateTime? _from;
  DateTime? _to;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick(bool from) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: (from ? _from : _to) ?? _from ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 1, now.month, now.day),
    );
    if (d == null) return;
    setState(() {
      if (from) {
        _from = d;
        if (_to == null || _to!.isBefore(d)) _to = d;
      } else {
        _to = d;
      }
    });
  }

  Future<void> _send() async {
    if (_from == null || _to == null) {
      _demo(context, 'Pick the first and last day.');
      return;
    }
    setState(() => _busy = true);
    try {
      await StaffService.requestLeave(_school, from: _from!, to: _to!, reason: _reason.text);
      ActivityLog.log('Asked for staff leave', detail: '${StaffService.dateKey(_from!)} to ${StaffService.dateKey(_to!)}');
      _reason.clear();
      setState(() {
        _from = null;
        _to = null;
      });
      if (mounted) _demo(context, 'Leave request sent to the school admin.');
    } catch (e) {
      if (mounted) _demo(context, e is ArgumentError ? '${e.message}' : AuthService.friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel(StaffLeave l) async {
    try {
      await StaffService.cancelLeave(_school, l.id);
      ActivityLog.log('Cancelled staff leave', detail: '${l.from} to ${l.to}');
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  static Color _color(String status) => switch (status) {
        StaffService.approved => AppColors.teal,
        StaffService.rejected => AppColors.danger,
        StaffService.cancelled => AppColors.muted,
        _ => const Color(0xFFF59E0B),
      };

  static String _label(String status) => switch (status) {
        StaffService.approved => 'Approved',
        StaffService.rejected => 'Rejected',
        StaffService.cancelled => 'Cancelled',
        _ => 'Waiting',
      };

  @override
  Widget build(BuildContext context) => ListView(
        padding: _pad,
        children: [
          const _Title('My leave', sub: 'Ask the school admin for leave'),
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pick(true),
                        icon: const Icon(Icons.event_rounded),
                        label: Text(_from == null ? 'From' : 'From ${StaffService.dateKey(_from!)}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pick(false),
                        icon: const Icon(Icons.event_rounded),
                        label: Text(_to == null ? 'To' : 'To ${StaffService.dateKey(_to!)}'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(controller: _reason, decoration: const InputDecoration(labelText: 'Reason'), maxLength: 500, maxLines: 2),
                FilledButton.icon(
                  onPressed: _busy ? null : _send,
                  icon: const Icon(Icons.send_rounded),
                  label: Text(_busy ? 'Sending...' : 'Send request'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          StreamBuilder<List<StaffLeave>>(
            stream: _mine,
            builder: (context, snap) {
              if (snap.hasError) return _Card(child: Text('Could not load your requests: ${AuthService.friendly(snap.error!)}'));
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final list = snap.data!;
              if (list.isEmpty) return const _Card(child: Text('No leave requests yet.'));
              return Column(
                children: [
                  for (final l in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _Card(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${l.from} to ${l.to} \u00B7 ${l.days} day${l.days == 1 ? '' : 's'}',
                                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                                  Text(l.reason, style: const TextStyle(color: AppColors.muted)),
                                  if (l.decidedByName.isNotEmpty)
                                    Text('${_label(l.status)} by ${l.decidedByName}${l.adminNote.isEmpty ? '' : ': ${l.adminNote}'}',
                                        style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                                ],
                              ),
                            ),
                            Chip(
                              label: Text(_label(l.status)),
                              labelStyle: TextStyle(color: _color(l.status), fontWeight: FontWeight.w700),
                            ),
                            if (l.status == StaffService.pending)
                              IconButton(tooltip: 'Cancel request', icon: const Icon(Icons.close), onPressed: () => _cancel(l)),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      );
}

// ------------------------------------------------------------ TEACHER HOME: live "To do today" and "Class performance"

/// Today's jobs, worked out from live data: attendance not yet taken for the classes the teacher is
/// in charge of, and tests whose marks are not published yet.
class _TodayTodo extends StatefulWidget {
  const _TodayTodo({required this.onOpen});
  final void Function(int) onOpen;

  @override
  State<_TodayTodo> createState() => _TodayTodoState();
}

class _TodayTodoState extends State<_TodayTodo> {
  final _school = AuthService.profile?.schoolId ?? '';
  late final Future<List<(String, bool)>> _attendance = _loadAttendance();
  late final Stream<List<Assessment>> _tests = MarksService.watchMine(_school);
  late final Stream<List<Homework>> _homework = HomeworkService.watchMine(_school);

  Future<List<(String, bool)>> _loadAttendance() async {
    final t = await TimetableService.teacherInfo();
    return [
      for (final c in t.inCharge) (c, await AttendanceService.load(_school, c, DateTime.now()) != null),
    ];
  }

  @override
  Widget build(BuildContext context) => _Card(
        child: FutureBuilder<List<(String, bool)>>(
          future: _attendance,
          builder: (context, att) => StreamBuilder<List<Assessment>>(
            stream: _tests,
            builder: (context, tests) => StreamBuilder<List<Homework>>(
              stream: _homework,
              builder: (context, hw) {
                if (att.hasError || tests.hasError || hw.hasError) {
                  return Text('Could not load: ${AuthService.friendly(att.error ?? tests.error ?? hw.error!)}');
                }
                if (!att.hasData || !tests.hasData || !hw.hasData) return const Center(child: CircularProgressIndicator());
                final today = AttendanceService.dateKey(DateTime.now());
                final postedToday = hw.data!.where((h) => h.createdAt != null && AttendanceService.dateKey(h.createdAt!) == today).length;
                final unpublished = tests.data!.where((a) => !a.published).toList();
                final rows = <Widget>[
                  for (final (c, done) in att.data!)
                    _todo(Icons.how_to_reg_rounded, done ? 'Attendance taken: ${TimetableService.labelFor(c)}' : 'Take attendance: ${TimetableService.labelFor(c)}',
                        done ? 'Done for today' : 'Not taken yet today', () => widget.onOpen(1)),
                  _todo(Icons.menu_book_rounded, postedToday == 0 ? 'Post homework' : 'Homework posted today',
                      postedToday == 0 ? 'Nothing posted yet today' : '$postedToday task${postedToday == 1 ? '' : 's'} posted', () => widget.onOpen(2)),
                  for (final a in unpublished.take(3))
                    _todo(Icons.edit_note_rounded, 'Publish marks: ${a.name}', '${a.subject} \u00B7 ${TimetableService.labelFor(a.classId)} \u00B7 out of ${a.maxMarks}',
                        () => widget.onOpen(3)),
                ];
                return Column(
                  children: [
                    for (final (i, r) in rows.indexed) ...[if (i > 0) const Divider(height: 18), r],
                  ],
                );
              },
            ),
          ),
        ),
      );
}

/// A bar for each child's mark in the teacher's latest test that has marks entered.
class _ClassPerformance extends StatefulWidget {
  const _ClassPerformance();

  @override
  State<_ClassPerformance> createState() => _ClassPerformanceState();
}

class _ClassPerformanceState extends State<_ClassPerformance> {
  final _school = AuthService.profile?.schoolId ?? '';
  late final Future<(Assessment, List<(String, num)>)?> _data = _load();

  Future<(Assessment, List<(String, num)>)?> _load() async {
    final tests = await MarksService.watchMine(_school).first;
    for (final a in tests.take(5)) {
      final marks = await MarksService.marksFor(_school, a);
      final scored = {for (final e in marks.entries) if (e.value.marks != null && !e.value.absent) e.key: e.value.marks!};
      if (scored.isEmpty) continue;
      final students = await AttendanceService.students(_school, a.classId);
      final names = {for (final s in students) s.uid: s.name};
      return (a, [for (final e in scored.entries) (names[e.key] ?? 'Student', e.value)]);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => _Card(
        child: FutureBuilder<(Assessment, List<(String, num)>)?>(
          future: _data,
          builder: (context, snap) {
            if (snap.hasError) return Text('Could not load marks: ${AuthService.friendly(snap.error!)}');
            if (snap.connectionState != ConnectionState.done) return const SizedBox(height: 150, child: Center(child: CircularProgressIndicator()));
            final d = snap.data;
            if (d == null) return const Text('No marks entered yet. Enter marks for a test and they show here.', style: TextStyle(color: AppColors.muted));
            final (test, rows) = d;
            final max = test.maxMarks <= 0 ? 1 : test.maxMarks;
            final avg = rows.fold<num>(0, (a, r) => a + r.$2) / rows.length;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${test.name} \u00B7 ${test.subject} \u00B7 ${TimetableService.labelFor(test.classId)}',
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                Text('Class average ${avg.toStringAsFixed(1)} out of ${test.maxMarks}${test.published ? '' : ' (not published yet)'}',
                    style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                const SizedBox(height: 10),
                SizedBox(
                  height: 150,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final (name, m) in rows)
                          SizedBox(
                            width: 44,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(m == m.roundToDouble() ? '${m.round()}' : m.toStringAsFixed(1),
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.navy)),
                                const SizedBox(height: 4),
                                TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: (m / max).clamp(0, 1).toDouble()),
                                  duration: const Duration(milliseconds: 800),
                                  curve: Curves.easeOutCubic,
                                  builder: (_, v, _) => Container(
                                    width: 28,
                                    height: 100 * v,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                          colors: [AppColors.teal, AppColors.navy2], begin: Alignment.bottomCenter, end: Alignment.topCenter),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(name.split(' ').first,
                                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: AppColors.muted)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
}
