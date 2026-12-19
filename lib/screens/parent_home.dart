import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import 'dart:async';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../services/activity_log.dart';
import '../services/attendance_service.dart';
import '../services/auth_service.dart';
import '../services/bus_service.dart';
import '../services/chat_service.dart';
import '../services/event_service.dart';
import '../services/fee_service.dart';
import '../services/focus_service.dart';
import '../services/homework_service.dart';
import '../services/leave_service.dart';
import '../services/marks_service.dart';
import '../services/meeting_service.dart';
import '../services/parent_link_service.dart';
import '../services/progress_service.dart';
import '../services/quiz_service.dart';
import '../services/review_service.dart';
import '../services/timetable_service.dart';
import '../services/weather_service.dart';
import '../services/report_export.dart';
import '../services/school_brand.dart';
import '../theme.dart';
import 'reports_page.dart' show saveExport;
import '../widgets/school_brand_widgets.dart';
import '../widgets/bus_map.dart';
import '../widgets/chat_view.dart';
import '../widgets/events_view.dart';
import '../widgets/file_chips.dart';
import '../widgets/notifications_view.dart';
import '../widgets/motion.dart';

/// The student's photo chosen from the device. Kept in memory while the app runs.
Uint8List? _studentPhoto;

/// Circle with the student's photo, or initials until a photo is chosen. Tap to pick one.
class _PhotoAvatar extends StatefulWidget {
  const _PhotoAvatar({this.radius = 30});
  final double radius;

  @override
  State<_PhotoAvatar> createState() => _PhotoAvatarState();
}

class _PhotoAvatarState extends State<_PhotoAvatar> {
  Future<void> _pick() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 400, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() => _studentPhoto = bytes);
  }

  @override
  Widget build(BuildContext context) {
    final photo = _studentPhoto;
    return GestureDetector(
      onTap: _pick,
      child: Stack(
        children: [
          CircleAvatar(
            radius: widget.radius,
            backgroundColor: AppColors.gold,
            backgroundImage: photo == null ? null : MemoryImage(photo),
            child: photo == null
                ? Text(
                    'SS',
                    style: TextStyle(color: Colors.white, fontSize: widget.radius * 0.65, fontWeight: FontWeight.w800),
                  )
                : null,
          ),
          const Positioned(
            right: 0,
            bottom: 0,
            child: CircleAvatar(
              radius: 11,
              backgroundColor: AppColors.navy2,
              child: Icon(Icons.camera_alt, size: 12, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

const _pad = EdgeInsets.fromLTRB(16, 12, 16, 24);

/// One soft colour used for every box, and a slightly deeper one for the selected chip.
const _pink = Color(0xFFBAE6FD);        // sky 200 (boxes and chips)
const _pinkSelected = Color(0xFF7DD3FC); // sky 300 (selected chip)
const _pinkEdge = Color(0xFF7DD3FC);     // sky 300 (borders)

class _Section {
  const _Section(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

/// All 16 parent sections, in the order the parent asked for.
/// Each section has its own colour.
const _sections = <_Section>[
  _Section('Home', Icons.home_rounded, Color(0xFF0EA5E9)),
  _Section('Notifications', Icons.notifications_rounded, Color(0xFFE11D48)),
  _Section('Attendance', Icons.how_to_reg_rounded, Color(0xFF16A34A)),
  _Section('Homework', Icons.menu_book_rounded, Color(0xFFF97316)),
  _Section('Report card', Icons.workspace_premium_rounded, Color(0xFF7C3AED)),
  _Section('Student profile', Icons.person_rounded, Color(0xFF2563EB)),
  _Section('Online payment', Icons.payments_rounded, Color(0xFFDC2626)),
  _Section('Teachers', Icons.school_rounded, Color(0xFF0D9488)),
  _Section('Events', Icons.celebration_rounded, Color(0xFFEA580C)),
  _Section('Exam planner', Icons.event_note_rounded, Color(0xFF4F46E5)),
  _Section('Message teacher', Icons.chat_bubble_outline_rounded, Color(0xFFDB2777)),
  _Section('Request leave', Icons.beach_access_outlined, Color(0xFFCA8A04)),
  _Section('Book meeting', Icons.event_available_outlined, Color(0xFF0891B2)),
  _Section('Timetable', Icons.schedule_rounded, Color(0xFF65A30D)),
  _Section('Bus tracking', Icons.directions_bus_outlined, Color(0xFF059669)),
  _Section('Progress', Icons.insights_outlined, Color(0xFF9333EA)),
  _Section('Teacher reviews', Icons.rate_review_outlined, Color(0xFFEAB308)),
];

class ParentHome extends StatefulWidget {
  const ParentHome({super.key});

  @override
  State<ParentHome> createState() => _ParentHomeState();
}

class _ParentHomeState extends State<ParentHome> {
  int _tab = 0;
  NotificationHub? _hub;

  /// Opens a section by its label (used by alerts).
  void _openSection(String label) {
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
      _hub = NotificationHub(
        schoolId: schoolId,
        classIds: ParentLinkService.myChildren().then((c) => [for (final x in c) x.classId]),
      )..onNew = (n) {
          if (mounted) showNewAlert(context, n, _openSection);
        };
    }
  }

  Widget _page() {
    switch (_tab) {
      case 0:
        return const _HomePage();
      case 1:
        return _NotificationsPage(hub: _hub, onOpen: _openSection);
      case 2:
        return const _AttendancePage();
      case 3:
        return const _HomeworkPage();
      case 4:
        return const _ReportPage();
      case 5:
        return const _ProfilePage();
      case 6:
        return const _PaymentsPage();
      case 7:
        return const _TeachersPage();
      case 8:
        return const _EventsPage();
      case 9:
        return const _ExamPage();
      case 10:
        return const _MessagePage();
      case 11:
        return const _LeavePage();
      case 12:
        return const _MeetingPage();
      case 13:
        return const _TimetablePage();
      case 14:
        return const _BusPage();
      case 16:
        return const _ReviewsPage();
      default:
        return const _ProgressPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 800;
    return Scaffold(
      backgroundColor: AppColors.bg,
      // On a phone the vertical list opens from the menu button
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
                bell: AlertBell(hub: _hub, onTap: () => _go(1)),
                onMenu: wide ? null : () => Scaffold.of(ctx).openDrawer(),
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  // On a laptop the vertical list stays on the left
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
                child: KeyedSubtree(
                  key: ValueKey(_tab),
                  child: _Tint(color: _sections[_tab].color, child: _page()),
                ),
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
  const _TopBar({required this.bell, this.onMenu});
  final Widget bell;
  final VoidCallback? onMenu;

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
                const Text('PARENT APP', style: TextStyle(fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700, color: AppColors.teal)),
              ],
            ),
          ),
          bell,
          const _PhotoAvatar(radius: 20),
        ],
      ),
    );
  }
}

/// The 16 sections as a vertical list, one per row.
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

/// Passes the current section's colour down to every card on that page.
class _Tint extends InheritedWidget {
  const _Tint({required this.color, required super.child});

  final Color color;

  /// A very light tint of the section colour, for card backgrounds.
  static Color surface(BuildContext context) => _pink;

  /// A soft border for the boxes.
  static Color edge(BuildContext context) => _pinkEdge;

  @override
  bool updateShouldNotify(_Tint oldWidget) => oldWidget.color != color;
}

/// White card used across the app. Each card rises into place as it appears.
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
          color: _Tint.surface(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _Tint.edge(context)),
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

void _demo(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// Columns: fewer on a phone, more on a laptop or desktop window.
int _cols(BuildContext context, int phone, int wide) =>
    MediaQuery.sizeOf(context).width >= 800 ? wide : phone;

// ------------------------------------------------------------ 1. HOME

class _HomePage extends StatelessWidget {
  const _HomePage();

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
              child: Stack(
                children: [
                  Positioned(right: -30, top: -40, child: _glow(120)),
                  Positioned(right: 40, bottom: -50, child: _glow(90)),
                  Row(
                    children: [
                      const _PhotoAvatar(radius: 30),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Good morning,', style: TextStyle(color: Colors.white70, fontSize: 14)),
                            _ChildText((c) => c?.name ?? '', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                            SizedBox(height: 2),
                            _ChildText(
                              (c) => c == null
                                  ? 'Child not linked yet'
                                  : [TimetableService.labelFor(c.classId), if (c.rollNo.isNotEmpty) 'Roll ${c.rollNo}'].join(' · '),
                              style: TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: _cols(context, 2, 4),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 2.0,
          children: [
            _stat(Icons.how_to_reg_rounded, const Color(0xFF16A34A),
                const _MonthAttendance(style: _statStyle), 'Attendance (this month)', 0),
            _stat(Icons.menu_book_rounded, const Color(0xFFF97316),
                const _PendingHomework(style: _statStyle), 'Homework pending', 80),
            _stat(Icons.payments_rounded, const Color(0xFFDC2626),
                const _FeesDue(style: _statStyle), 'Fees due', 160),
            _stat(Icons.event_note_rounded, const Color(0xFF4F46E5),
                const _NextExam(style: _statStyle), 'Next exam', 240),
          ],
        ),
        ..._homeExtras(),
      ],
    );
  }

  Widget _glow(double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.10)),
      );

  Widget _stat(IconData icon, Color color, Widget value, String label, int delay) => _Card(
        delayMs: delay,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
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

// ------------------------------------------------------------ 2. NOTIFICATIONS

class _NotificationsPage extends StatelessWidget {
  const _NotificationsPage({required this.hub, required this.onOpen});
  final NotificationHub? hub;
  final void Function(String section) onOpen;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: _pad,
      children: [
        const _Title('Notifications', sub: 'Latest updates from the school'),
        AlertList(hub: hub, onOpen: onOpen),
      ],
    );
  }
}

// ------------------------------------------------------------ 3. ATTENDANCE



const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];
const _weekHeads = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// A day's status from the teacher's saved attendance. Sundays with nothing marked are holidays;
/// other days with nothing marked have no record yet.
String? _dayStatus(Map<int, String> marked, int year, int month, int day) {
  final s = marked[day];
  if (s != null) return s;
  if (DateTime(year, month, day).weekday == DateTime.sunday) return 'Holiday';
  return null;
}

/// One colour per attendance status.
Color _statusColor(String? status) {
  switch (status) {
    case 'Present':
      return const Color(0xFF86EFAC); // green
    case 'Late':
      return const Color(0xFFFDE68A); // amber
    case 'Absent':
      return const Color(0xFFFCA5A5); // red
    case 'Leave':
      return const Color(0xFFA5F3FC); // cyan
    case 'Holiday':
      return const Color(0xFFDDD6FE); // purple
    default:
      return Colors.white; // no record yet
  }
}

class _AttendancePage extends StatefulWidget {
  const _AttendancePage();

  @override
  State<_AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<_AttendancePage> {
  final int _year = DateTime.now().year;
  int _month = DateTime.now().month;
  LinkedChild? _child;
  bool _noChild = false;
  String? _error;
  Map<int, String> _marked = const {}; // day of month -> status, from the teacher's attendance
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Loads the linked child (once) and their attendance for the selected month.
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _child ??= await ParentLinkService.myChild();
      if (_child == null) {
        if (mounted) setState(() => _noChild = true);
        return;
      }
      final month = _month;
      final marked = await AttendanceService.studentMonth(_child!.schoolId, _child!.uid, DateTime(_year, month));
      if (mounted && month == _month) setState(() => _marked = marked); // ignore a month the parent already left
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.friendly(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_noChild) {
      return ListView(padding: _pad, children: const [
        _Title('Attendance', sub: 'Day by day, for every month'),
        _Card(child: Text('Your child is not linked to your login yet. Please ask the school office to add your email as the parent email on your child\'s record.')),
      ]);
    }
    final days = DateTime(_year, _month + 1, 0).day;
    final offset = DateTime(_year, _month, 1).weekday - 1; // empty cells before day 1

    var present = 0, late = 0, absent = 0;
    final cells = <Widget>[
      for (var i = 0; i < offset; i++) const SizedBox(),
    ];
    for (var d = 1; d <= days; d++) {
      final s = _dayStatus(_marked, _year, _month, d);
      if (s == 'Present') present++;
      if (s == 'Late') late++;
      if (s == 'Absent') absent++;
      cells.add(_dayCell(d, s));
    }

    return ListView(
      padding: _pad,
      children: [
        _Title('Attendance', sub: _child == null ? 'Day by day, for every month' : '${_child!.name} · day by day'),
        if (_error != null) ...[
          _Card(child: Text('Could not load attendance: $_error')),
          const SizedBox(height: 12),
        ],
        if (_loading) const LinearProgressIndicator(minHeight: 2),

        // Month chips, January to December
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 12,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final on = i + 1 == _month;
              return Material(
                color: on ? _pinkSelected : _pink,
                shape: StadiumBorder(side: BorderSide(color: _pinkEdge)),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () {
                    setState(() => _month = i + 1);
                    _load();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Text(
                      _monthNames[i].substring(0, 3),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        // Month total
        _Card(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _count('Present', present, AppColors.teal),
              _count('Late', late, AppColors.gold),
              _count('Absent', absent, AppColors.danger),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Calendar grid
        _Card(
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              Text(
                '${_monthNames[_month - 1]} $_year',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.navy),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final h in _weekHeads)
                    Expanded(
                      child: Text(
                        h,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.muted),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 7,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                childAspectRatio: 1.15,
                children: cells,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            _Legend(color: _statusColor('Present'), label: 'Present'),
            _Legend(color: _statusColor('Late'), label: 'Late'),
            _Legend(color: _statusColor('Absent'), label: 'Absent'),
            _Legend(color: _statusColor('Leave'), label: 'Leave'),
            _Legend(color: _statusColor('Holiday'), label: 'Holiday'),
            _Legend(color: Colors.white, label: 'No record yet'),
          ],
        ),
      ],
    );
  }

  Widget _count(String label, int value, Color color) => RiseIn(
        child: Column(
          children: [
            Text('$value', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
            Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ],
        ),
      );

  Widget _dayCell(int day, String? status) {
    // Each status has its own colour. White means no record yet.
    final color = _statusColor(status);
    final label = status ?? '—';
    final filled = status != null;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: filled ? color : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: filled ? color : AppColors.line),
        boxShadow: filled
            ? [BoxShadow(color: color.withValues(alpha: 0.30), blurRadius: 6, offset: const Offset(0, 3))]
            : const [],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$day',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.navy),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: AppColors.navy),
          ),
        ],
      ),
    );
  }
}
class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
      ],
    );
  }
}

// ------------------------------------------------------------ 4. HOMEWORK

class _HomeworkPage extends StatefulWidget {
  const _HomeworkPage();

  @override
  State<_HomeworkPage> createState() => _HomeworkPageState();
}

class _HomeworkPageState extends State<_HomeworkPage> {
  LinkedChild? _child;
  bool _noChild = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    ParentLinkService.myChild().then((c) {
      if (mounted) setState(() => c == null ? _noChild = true : _child = c);
    }).catchError((Object e) {
      if (mounted) setState(() => _error = AuthService.friendly(e));
    });
  }

  Future<void> _tick(Homework h, bool done) async {
    try {
      await HomeworkService.setDone(_child!.schoolId, h, _child!.uid, done);
      ActivityLog.log(done ? 'Marked homework done' : 'Marked homework not done', detail: '${h.subject}: ${h.task}');
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = _child;
    return ListView(
      padding: _pad,
      children: [
        _Title('Homework', sub: child == null ? 'Tick a task when it is done' : '${child.name} · tick a task when it is done'),
        if (_error != null) _Card(child: Text('Could not load homework: $_error')),
        if (_noChild)
          const _Card(child: Text('Your child is not linked to your login yet. Please ask the school office to add your email as the parent email on your child\'s record.')),
        if (child == null && !_noChild && _error == null) const LinearProgressIndicator(minHeight: 2),
        if (child != null && child.classId.isEmpty)
          const _Card(child: Text('Your child has no class yet. Please ask the school office.')),
        if (child != null && child.classId.isNotEmpty)
          StreamBuilder<List<Homework>>(
            stream: HomeworkService.watchClass(child.schoolId, child.classId),
            builder: (context, hwSnap) => StreamBuilder<Map<String, bool>>(
              stream: HomeworkService.watchDone(child.schoolId, child.uid),
              builder: (context, doneSnap) {
                final err = hwSnap.error ?? doneSnap.error;
                if (err != null) return _Card(child: Text('Could not load homework: ${AuthService.friendly(err)}'));
                if (!hwSnap.hasData) return const LinearProgressIndicator(minHeight: 2);
                final list = hwSnap.data!;
                final doneMap = doneSnap.data ?? const <String, bool>{};
                if (list.isEmpty) return const _Card(child: Text('No homework yet.'));
                return Column(
                  children: [
                    for (var i = 0; i < list.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _Card(
                          delayMs: i * 70,
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                          child: Row(
                            children: [
                              Checkbox(
                                value: doneMap[list[i].id] ?? false,
                                activeColor: AppColors.teal,
                                onChanged: (v) => _tick(list[i], v ?? false),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      list[i].teacherName.isEmpty ? list[i].subject : '${list[i].subject} · ${list[i].teacherName}',
                                      style: const TextStyle(color: AppColors.teal, fontWeight: FontWeight.w700, fontSize: 13),
                                    ),
                                    Text(
                                      list[i].task,
                                      style: TextStyle(
                                        decoration: (doneMap[list[i].id] ?? false) ? TextDecoration.lineThrough : null,
                                        color: (doneMap[list[i].id] ?? false) ? AppColors.muted : AppColors.navy,
                                      ),
                                    ),
                                    Text('Due: ${list[i].due}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                                    FileChips(files: list[i].attachments),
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
          ),
      ],
    );
  }
}

/// How much of the child's homework is not ticked done yet (for the home page).
class _PendingHomework extends StatefulWidget {
  const _PendingHomework({required this.style});
  final TextStyle style;

  @override
  State<_PendingHomework> createState() => _PendingHomeworkState();
}

class _PendingHomeworkState extends State<_PendingHomework> {
  final Future<LinkedChild?> _child = ParentLinkService.myChild();

  @override
  Widget build(BuildContext context) {
    Widget count(int n) => CountUp(value: n.toDouble(), format: (v) => '${v.round()}', style: widget.style);
    return FutureBuilder<LinkedChild?>(
      future: _child,
      builder: (context, c) {
        final child = c.data;
        if (child == null || child.classId.isEmpty) return count(0);
        return StreamBuilder<List<Homework>>(
          stream: HomeworkService.watchClass(child.schoolId, child.classId),
          builder: (context, hw) => StreamBuilder<Map<String, bool>>(
            stream: HomeworkService.watchDone(child.schoolId, child.uid),
            builder: (context, done) {
              final d = done.data ?? const <String, bool>{};
              return count((hw.data ?? const <Homework>[]).where((h) => d[h.id] != true).length);
            },
          ),
        );
      },
    );
  }
}

// ------------------------------------------------------------ 5. REPORT CARD

class _ReportPage extends StatefulWidget {
  const _ReportPage();

  @override
  State<_ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<_ReportPage> {
  final Future<LinkedChild?> _child = ParentLinkService.myChild();
  Stream<List<Mark>>? _marks;
  String? _term;

  static String _fmt(num n) => n == n.roundToDouble() ? '${n.round()}' : n.toStringAsFixed(1);

  /// The child's report card for [term] as a PDF, made on this device.
  Future<void> _downloadPdf(String term, List<ReportRow> rows) async {
    final child = await _child;
    if (child == null || !mounted) return;
    final label = '${child.data['className'] ?? ''} ${child.data['section'] ?? ''}'.trim();
    try {
      final bytes = await ReportExport.reportCardsPdf(
          SchoolBrand.name, SchoolBrand.logo, label, term, [CardData(name: child.name, rollNo: child.rollNo, rows: rows)]);
      if (!mounted) return;
      await saveExport(context, 'report_card_${ReportExport.fileSafe(child.name)}_${ReportExport.fileSafe(term)}.pdf', bytes, ReportExport.pdfType);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not make the PDF: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LinkedChild?>(
      future: _child,
      builder: (context, c) {
        final child = c.data;
        if (child != null) _marks ??= MarksService.watchStudentMarks(child.schoolId, child.uid);
        return ListView(
          padding: _pad,
          children: [
            _Title('Report card', sub: child == null ? 'Marks and grades' : '${child.name} · marks and grades'),
            if (c.hasError) _Card(child: Text('Could not load the report card: ${AuthService.friendly(c.error!)}')),
            if (c.connectionState != ConnectionState.done) const LinearProgressIndicator(minHeight: 2),
            if (c.connectionState == ConnectionState.done && !c.hasError && child == null)
              const _Card(child: Text('Your child is not linked to your login yet. Please ask the school office to add your email as the parent email on your child\'s record.')),
            if (child != null)
              StreamBuilder<List<Mark>>(
                stream: _marks,
                builder: (context, snap) {
                  if (snap.hasError) return _Card(child: Text('Could not load marks: ${AuthService.friendly(snap.error!)}'));
                  if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
                  final card = MarksService.reportCard(snap.data!);
                  if (card.isEmpty) {
                    return const _Card(child: Text('No marks published yet. They appear here once the teacher publishes a test.'));
                  }
                  final term = card.containsKey(_term) ? _term! : card.keys.last;
                  final rows = card[term]!;
                  final obtained = rows.fold<num>(0, (a, r) => a + r.obtained);
                  final max = rows.fold<num>(0, (a, r) => a + r.max);
                  final overall = max == 0 ? 0.0 : obtained * 100 / max;
                  final tests = snap.data!.where((m) => m.term == term).toList()
                    ..sort((a, b) => '${a.subject}${a.name}'.compareTo('${b.subject}${b.name}'));
                  return _reportBody(card.keys.toList(), term, rows, obtained, max, overall, tests);
                },
              ),
          ],
        );
      },
    );
  }

  Widget _reportBody(List<String> terms, String term, List<ReportRow> rows, num obtained, num max, double overall, List<Mark> tests) {
    const head = TextStyle(color: Colors.white, fontWeight: FontWeight.w700);
    Widget cell(String t, {bool center = true, TextStyle? style}) =>
        Padding(padding: const EdgeInsets.all(12), child: Text(t, textAlign: center ? TextAlign.center : TextAlign.start, style: style));
    const gradeStyle = TextStyle(color: AppColors.teal, fontWeight: FontWeight.w700);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          children: [
            for (final t in terms) ChoiceChip(label: Text(t), selected: t == term, onSelected: (_) => setState(() => _term = t)),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _downloadPdf(term, rows),
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('Download PDF'),
          ),
        ),
        const SizedBox(height: 12),
        RiseIn(
          child: Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            color: _Tint.surface(context),
            child: Table(
              columnWidths: const {0: FlexColumnWidth(2.2), 1: FlexColumnWidth(1.2), 2: FlexColumnWidth(1), 3: FlexColumnWidth(1)},
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: AppColors.navy2),
                  children: [cell('Subject', center: false, style: head), cell('Marks', style: head), cell('%', style: head), cell('Grade', style: head)],
                ),
                for (var i = 0; i < rows.length; i++)
                  TableRow(
                    decoration: BoxDecoration(color: i.isEven ? Colors.transparent : Colors.white.withValues(alpha: 0.6)),
                    children: [
                      cell(rows[i].subject, center: false),
                      cell('${_fmt(rows[i].obtained)} / ${_fmt(rows[i].max)}'),
                      cell('${rows[i].percent.round()}%'),
                      cell(rows[i].grade, style: gradeStyle),
                    ],
                  ),
                TableRow(
                  decoration: BoxDecoration(color: AppColors.teal.withValues(alpha: 0.10)),
                  children: [
                    cell('Overall', center: false, style: const TextStyle(fontWeight: FontWeight.w800)),
                    cell('${_fmt(obtained)} / ${_fmt(max)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    cell('${overall.round()}%', style: const TextStyle(fontWeight: FontWeight.w800)),
                    cell(MarksService.grade(overall), style: gradeStyle),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text('Tests', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.navy)),
        const SizedBox(height: 8),
        for (final m in tests)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _Card(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${m.subject} · ${m.name}', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                        if (m.remark.isNotEmpty) Text(m.remark, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                      ],
                    ),
                  ),
                  Text(
                    m.absent ? 'Absent' : (m.marks == null ? 'Not entered' : '${_fmt(m.marks!)} / ${_fmt(m.maxMarks)}'),
                    style: TextStyle(fontWeight: FontWeight.w700, color: m.absent ? AppColors.danger : AppColors.navy),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------ 6. STUDENT PROFILE

class _ProfilePage extends StatefulWidget {
  const _ProfilePage();

  @override
  State<_ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<_ProfilePage> {
  final Future<LinkedChild?> _child = ParentLinkService.myChild();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LinkedChild?>(
      future: _child,
      builder: (context, c) {
        final child = c.data;
        final d = child?.data ?? const <String, dynamic>{};
        String v(String key) => '${d[key] ?? ''}'.trim();
        return ListView(
          padding: _pad,
          children: [
            // The student's own photo, large, so the parent can see their child
            Center(
              child: Column(
                children: [
                  const _PhotoAvatar(radius: 56),
                  const SizedBox(height: 8),
                  Text(child?.name ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.navy)),
                  const Text('Tap the photo to change it', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const _Title('Student profile'),
            if (c.hasError) _Card(child: Text('Could not load the profile: ${AuthService.friendly(c.error!)}')),
            if (c.connectionState != ConnectionState.done) const LinearProgressIndicator(minHeight: 2),
            if (c.connectionState == ConnectionState.done && !c.hasError && child == null)
              const _Card(child: Text('Your child is not linked to your login yet. Please ask the school office to add your email as the parent email on your child\'s record.')),
            if (child != null)
              _Card(
                child: Column(
                  children: [
                    _InfoRow('Name', child.name),
                    _InfoRow('Class', child.classId.isEmpty ? 'Not set' : TimetableService.labelFor(child.classId)),
                    _InfoRow('Roll number', child.rollNo.isEmpty ? 'Not set' : child.rollNo),
                    if (child.classId.isNotEmpty) _ClassTeacherRow(child),
                    if (v('age').isNotEmpty) _InfoRow('Age', v('age')),
                    if (v('bloodGroup').isNotEmpty) _InfoRow('Blood group', v('bloodGroup')),
                    if (v('parentName').isNotEmpty) _InfoRow('Parent', v('parentName')),
                    if (v('parentEmail').isNotEmpty) _InfoRow('Parent mobile', AuthService.shownId(v('parentEmail'))),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The "Class teacher" row for the child's class (from classes/{classId}).
class _ClassTeacherRow extends StatefulWidget {
  const _ClassTeacherRow(this.child);
  final LinkedChild child;

  @override
  State<_ClassTeacherRow> createState() => _ClassTeacherRowState();
}

class _ClassTeacherRowState extends State<_ClassTeacherRow> {
  late final _info = TimetableService.classInfo(widget.child.schoolId, widget.child.classId);

  @override
  Widget build(BuildContext context) => FutureBuilder<ClassInfo>(
        future: _info,
        builder: (context, s) {
          final name = s.data?.classTeacherName ?? '';
          return _InfoRow('Class teacher', s.hasError ? '—' : (s.hasData ? (name.isEmpty ? 'Not set' : name) : '…'));
        },
      );
}

/// A line of text about the linked child (empty while loading).
class _ChildText extends StatefulWidget {
  const _ChildText(this.text, {this.style});
  final String Function(LinkedChild? child) text;
  final TextStyle? style;

  @override
  State<_ChildText> createState() => _ChildTextState();
}

class _ChildTextState extends State<_ChildText> {
  final Future<LinkedChild?> _child = ParentLinkService.myChild();

  @override
  Widget build(BuildContext context) => FutureBuilder<LinkedChild?>(
        future: _child,
        builder: (context, c) => Text(c.connectionState == ConnectionState.done ? widget.text(c.data) : '', style: widget.style),
      );
}

/// The child's attendance this month: present days out of marked school days (for the home page).
class _MonthAttendance extends StatefulWidget {
  const _MonthAttendance({required this.style});
  final TextStyle style;

  @override
  State<_MonthAttendance> createState() => _MonthAttendanceState();
}

class _MonthAttendanceState extends State<_MonthAttendance> {
  late final Future<Map<int, String>> _days = () async {
    final c = await ParentLinkService.myChild();
    if (c == null) return const <int, String>{};
    return AttendanceService.studentMonth(c.schoolId, c.uid, DateTime.now());
  }();

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<int, String>>(
        future: _days,
        builder: (context, snap) {
          final days = snap.data ?? const <int, String>{};
          final marked = days.values.where((s) => s == 'Present' || s == 'Absent' || s == 'Leave').length;
          if (marked == 0) return Text('—', style: widget.style);
          final present = days.values.where((s) => s == 'Present').length;
          return CountUp(value: present * 100 / marked, format: (v) => '${v.round()}%', style: widget.style);
        },
      );
}

// ------------------------------------------------------------ 7. ONLINE PAYMENT

/// The child's fees with what has been paid, as one stream: (fee, payment or null).
typedef _FeeLine = (FeeItem fee, FeePayment? paid);

Stream<List<_FeeLine>?> _childFees() async* {
  final c = await ParentLinkService.myChild();
  if (c == null) {
    yield null;
    return;
  }
  Map<String, FeePayment>? paid;
  List<FeeItem>? fees;
  final out = StreamController<List<_FeeLine>?>();
  void emit() {
    if (paid != null && fees != null) out.add([for (final f in fees!) (f, paid![f.id])]);
  }

  final s1 = FeeService.watchForClass(c.schoolId, c.classId).listen((v) {
    fees = v;
    emit();
  }, onError: out.addError);
  final s2 = FeeService.watchStudentPayments(c.schoolId, c.uid).listen((v) {
    paid = v;
    emit();
  }, onError: out.addError);
  out.onCancel = () async {
    await s1.cancel();
    await s2.cancel();
  };
  yield* out.stream;
}

class _PaymentsPage extends StatefulWidget {
  const _PaymentsPage();

  @override
  State<_PaymentsPage> createState() => _PaymentsPageState();
}

class _PaymentsPageState extends State<_PaymentsPage> {
  final _lines = _childFees();

  bool _paying = false;

  Future<void> _pay(FeeItem f) async {
    if (!FeeService.onlinePaymentsEnabled) {
      await showDialog<void>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text('Pay ₹${f.amount}'),
          content: const Text(
              'Online payment is being set up by the school and will open here soon. Until then please pay at the school office; '
              'the office records it and it shows here as paid with a receipt number.'),
          actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))],
        ),
      );
      return;
    }
    final child = await ParentLinkService.myChild();
    if (child == null || !mounted) return;
    setState(() => _paying = true);
    try {
      final paid = await FeeService.payOnline(child.schoolId, f, child.uid);
      if (paid) {
        ActivityLog.log('Paid a fee online', detail: f.title);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('₹${f.amount} paid. Thank you!')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Payment not completed: ${e is FirebaseFunctionsException ? (e.message ?? e.code) : e}. '
                'If money was taken, it is confirmed automatically within a few minutes.')));
      }
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<_FeeLine>?>(
        stream: _lines,
        builder: (context, snap) {
          final lines = snap.data;
          final due = [for (final l in lines ?? const <_FeeLine>[]) if (l.$2 == null) l.$1.amount].fold<int>(0, (a, b) => a + b);
          return ListView(
            padding: _pad,
            children: [
              const _Title('Online payment', sub: 'Fees for this student'),
              if (snap.hasError) _Card(child: Text('Could not load fees: ${AuthService.friendly(snap.error!)}')),
              if (!snap.hasData && !snap.hasError) const LinearProgressIndicator(minHeight: 2),
              if (snap.hasData && lines == null) const _Card(child: Text('Your child is not linked to your login yet.')),
              if (lines != null && lines.isEmpty) const _Card(child: Text('No fees have been added by the school yet.')),
              if (lines != null && lines.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(due == 0 ? 'All fees paid. Thank you!' : 'Total due: ₹$due',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.navy)),
                ),
              for (final (i, l) in (lines ?? const <_FeeLine>[]).indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _Card(
                    delayMs: i * 70,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l.$1.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(
                                l.$2 == null
                                    ? '₹${l.$1.amount} · due ${shortDate(l.$1.dueDate)}${l.$1.term.isEmpty ? '' : ' · ${l.$1.term}'}'
                                    : '₹${l.$2!.amount} paid (${l.$2!.method}) · Receipt ${l.$2!.receiptNo}',
                                style: const TextStyle(color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                        l.$2 != null
                            ? const Chip(label: Text('Paid'))
                            : FilledButton(onPressed: _paying ? null : () => _pay(l.$1), child: Text(_paying ? 'Please wait…' : 'Pay')),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      );
}

/// Home stat: total fees still due.
class _FeesDue extends StatefulWidget {
  const _FeesDue({required this.style});
  final TextStyle style;

  @override
  State<_FeesDue> createState() => _FeesDueState();
}

class _FeesDueState extends State<_FeesDue> {
  final _lines = _childFees();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<_FeeLine>?>(
        stream: _lines,
        builder: (context, snap) {
          if (snap.data == null) return Text('—', style: widget.style);
          final due = [for (final l in snap.data!) if (l.$2 == null) l.$1.amount].fold<int>(0, (a, b) => a + b);
          return CountUp(value: due.toDouble(), format: (v) => '₹${v.round()}', style: widget.style);
        },
      );
}

/// Home card: how much of the fees is paid.
class _FeesPaidCard extends StatefulWidget {
  const _FeesPaidCard();

  @override
  State<_FeesPaidCard> createState() => _FeesPaidCardState();
}

class _FeesPaidCardState extends State<_FeesPaidCard> {
  final _lines = _childFees();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<_FeeLine>?>(
        stream: _lines,
        builder: (context, snap) {
          final lines = snap.data ?? const <_FeeLine>[];
          final total = lines.fold<int>(0, (a, l) => a + l.$1.amount);
          final paid = lines.fold<int>(0, (a, l) => a + (l.$2 == null ? 0 : l.$1.amount));
          final ratio = total == 0 ? 0.0 : paid / total;
          return _Card(
            child: Row(
              children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(value: ratio, strokeWidth: 9, color: AppColors.teal, backgroundColor: Colors.white),
                      Text(total == 0 ? '—' : '${(ratio * 100).round()}%',
                          style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Fees paid', style: TextStyle(color: AppColors.muted)),
                      Text(total == 0 ? 'No fees yet' : '₹$paid of ₹$total',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.navy)),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      );
}

// ------------------------------------------------------------ 8. TEACHERS

class _TeachersPage extends StatefulWidget {
  const _TeachersPage();

  @override
  State<_TeachersPage> createState() => _TeachersPageState();
}

class _TeachersPageState extends State<_TeachersPage> {
  final Future<LinkedChild?> _child = ParentLinkService.myChild();
  Future<List<ChatContact>>? _teachers;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LinkedChild?>(
      future: _child,
      builder: (context, c) {
        final child = c.data;
        if (child != null && child.classId.isNotEmpty) {
          _teachers ??= ChatService.parentContacts(child.schoolId, child.uid, child.name, child.classId);
        }
        return ListView(
          padding: _pad,
          children: [
            _Title('Teachers', sub: child == null || child.classId.isEmpty ? 'Your child\'s teachers' : 'Teachers of ${TimetableService.labelFor(child.classId)}'),
            if (c.hasError) _Card(child: Text('Could not load: ${AuthService.friendly(c.error!)}')),
            if (c.connectionState != ConnectionState.done) const LinearProgressIndicator(minHeight: 2),
            if (c.connectionState == ConnectionState.done && !c.hasError && child == null)
              const _Card(child: Text('Your child is not linked to your login yet. Please ask the school office to add your email as the parent email on your child\'s record.')),
            if (child != null && child.classId.isEmpty)
              const _Card(child: Text('Your child has no class yet. Please ask the school office.')),
            if (_teachers != null)
              FutureBuilder<List<ChatContact>>(
                future: _teachers,
                builder: (context, t) {
                  if (t.hasError) return _Card(child: Text('Could not load teachers: ${AuthService.friendly(t.error!)}'));
                  if (!t.hasData) return const LinearProgressIndicator(minHeight: 2);
                  if (t.data!.isEmpty) return const _Card(child: Text('No teachers are assigned to this class yet.'));
                  final list = t.data!;
                  return Column(
                    children: [
                      for (var i = 0; i < list.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _Card(
                            delayMs: i * 70,
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: AppColors.tealSoft,
                                  child: Text(list[i].teacherName.isEmpty ? '?' : list[i].teacherName.substring(0, 1).toUpperCase(),
                                      style: const TextStyle(color: AppColors.teal, fontWeight: FontWeight.w700)),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(list[i].teacherName, style: const TextStyle(fontWeight: FontWeight.w700)),
                                      // the label is "Name · subjects[, class teacher]"
                                      Text(list[i].label.contains(' · ') ? list[i].label.substring(list[i].label.indexOf(' · ') + 3) : '',
                                          style: const TextStyle(color: AppColors.muted)),
                                    ],
                                  ),
                                ),
                                TextButton.icon(
                                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
                                  label: const Text('Message'),
                                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                                    builder: (_) => ChatScreen(schoolId: child!.schoolId, contact: list[i]),
                                  )),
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

// ------------------------------------------------------------ 9. EVENTS

/// Upcoming items for the parent's children: whole-school plus each child's class.
Stream<List<SchoolEvent>> _parentEvents() async* {
  final kids = await ParentLinkService.myChildren();
  if (kids.isEmpty) {
    yield const <SchoolEvent>[];
    return;
  }
  yield* EventService.watchForParent(kids.first.schoolId, [for (final k in kids) k.classId]);
}

class _EventsPage extends StatefulWidget {
  const _EventsPage();

  @override
  State<_EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<_EventsPage> {
  final _stream = _parentEvents();

  @override
  Widget build(BuildContext context) => ListView(
        padding: _pad,
        children: [
          const _Title('Events', sub: 'Upcoming school events'),
          EventList(stream: _stream, kind: EventService.event, emptyText: 'No upcoming events.'),
        ],
      );
}

// ------------------------------------------------------------ 10. EXAM PLANNER

class _ExamPage extends StatefulWidget {
  const _ExamPage();

  @override
  State<_ExamPage> createState() => _ExamPageState();
}

class _ExamPageState extends State<_ExamPage> {
  final _stream = _parentEvents();

  @override
  Widget build(BuildContext context) => ListView(
        padding: _pad,
        children: [
          const _Title('Exam planner', sub: 'Upcoming tests and exams'),
          EventList(stream: _stream, kind: EventService.exam, emptyText: 'No upcoming exams.'),
        ],
      );
}

/// Home stat: the date of the next exam, with its name underneath.
class _NextExam extends StatefulWidget {
  const _NextExam({required this.style});
  final TextStyle style;

  @override
  State<_NextExam> createState() => _NextExamState();
}

class _NextExamState extends State<_NextExam> {
  final _stream = _parentEvents();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<SchoolEvent>>(
        stream: _stream,
        builder: (context, snap) {
          final next = [for (final e in snap.data ?? const <SchoolEvent>[]) if (e.isExam) e];
          if (next.isEmpty) return Text('—', style: widget.style);
          return Text(shortDate(next.first.date), style: widget.style);
        },
      );
}

// ------------------------------------------------------------ 11. MESSAGE TEACHER

class _MessagePage extends StatefulWidget {
  const _MessagePage();

  @override
  State<_MessagePage> createState() => _MessagePageState();
}

class _MessagePageState extends State<_MessagePage> {
  final Future<LinkedChild?> _child = ParentLinkService.myChild();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LinkedChild?>(
      future: _child,
      builder: (context, c) {
        final child = c.data;
        return ListView(
          padding: _pad,
          children: [
            _Title('Message teacher', sub: child == null ? 'Talk with your child\'s teachers' : 'About ${child.name}'),
            if (c.hasError) _Card(child: Text('Could not load messages: ${AuthService.friendly(c.error!)}')),
            if (c.connectionState != ConnectionState.done) const LinearProgressIndicator(minHeight: 2),
            if (c.connectionState == ConnectionState.done && !c.hasError && child == null)
              const _Card(child: Text('Your child is not linked to your login yet. Please ask the school office to add your email as the parent email on your child\'s record.')),
            if (child != null)
              _ParentInbox(child: child),
          ],
        );
      },
    );
  }
}

class _ParentInbox extends StatefulWidget {
  const _ParentInbox({required this.child});
  final LinkedChild child;

  @override
  State<_ParentInbox> createState() => _ParentInboxState();
}

class _ParentInboxState extends State<_ParentInbox> {
  late final Stream<List<ChatThread>> _threads = ChatService.watchChildThreads(widget.child.schoolId, widget.child.uid);

  @override
  Widget build(BuildContext context) {
    final c = widget.child;
    return ChatInbox(
      schoolId: c.schoolId,
      threads: _threads,
      contacts: () => ChatService.parentContacts(c.schoolId, c.uid, c.name, c.classId),
      titleOf: (t) => t.teacherName,
      emptyText: 'No conversations yet. Tap "New message" to write to a teacher.',
    );
  }
}

// ------------------------------------------------------------ 12. REQUEST LEAVE

class _LeavePage extends StatefulWidget {
  const _LeavePage();

  @override
  State<_LeavePage> createState() => _LeavePageState();
}

/// Colour for a leave status.
Color _leaveColor(String status) => switch (status) {
      LeaveService.approved => AppColors.teal,
      LeaveService.rejected => AppColors.danger,
      LeaveService.cancelled => AppColors.muted,
      _ => AppColors.gold,
    };

String _leaveLabel(String status) => status.isEmpty ? '' : '${status[0].toUpperCase()}${status.substring(1)}';

class _LeavePageState extends State<_LeavePage> {
  final Future<LinkedChild?> _child = ParentLinkService.myChild();
  Stream<List<LeaveRequest>>? _requests;
  final _reason = TextEditingController();
  DateTime? _from;
  DateTime? _to;
  bool _sending = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick(bool first) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = await showDatePicker(
      context: context,
      initialDate: (first ? _from : _to) ?? _from ?? today,
      firstDate: today.subtract(const Duration(days: 30)), // leave already taken can be reported too
      lastDate: today.add(const Duration(days: 180)),
    );
    if (d == null) return;
    setState(() {
      if (first) {
        _from = d;
        if (_to == null || _to!.isBefore(d)) _to = d;
      } else {
        _to = d;
        if (_from == null || _from!.isAfter(d)) _from = d;
      }
    });
  }

  Future<void> _send(LinkedChild child) async {
    if (_from == null || _to == null || _reason.text.trim().isEmpty) {
      _demo(context, 'Pick the dates and write a reason.');
      return;
    }
    setState(() => _sending = true);
    try {
      await LeaveService.request(
        schoolId: child.schoolId,
        studentUid: child.uid,
        studentName: child.name,
        classId: child.classId,
        from: _from!,
        to: _to!,
        reason: _reason.text,
      );
      ActivityLog.log('Requested leave', detail: '${LeaveService.dateKey(_from!)} to ${LeaveService.dateKey(_to!)} · ${_reason.text.trim()}');
      if (mounted) {
        _demo(context, 'Leave request sent to the class teacher');
        setState(() {
          _from = null;
          _to = null;
          _reason.clear();
        });
      }
    } catch (e) {
      if (mounted) _demo(context, e is ArgumentError ? '${e.message}' : AuthService.friendly(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _cancel(LinkedChild child, LeaveRequest r) async {
    try {
      await LeaveService.cancel(child.schoolId, r.id);
      ActivityLog.log('Cancelled a leave request', detail: '${r.from} to ${r.to}');
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LinkedChild?>(
      future: _child,
      builder: (context, c) {
        final child = c.data;
        if (child != null) _requests ??= LeaveService.watchForChild(child.schoolId, child.uid);
        return ListView(
          padding: _pad,
          children: [
            _Title('Request leave', sub: child == null ? 'Leave for your child' : 'Leave for ${child.name}'),
            if (c.hasError) _Card(child: Text('Could not load: ${AuthService.friendly(c.error!)}')),
            if (c.connectionState != ConnectionState.done) const LinearProgressIndicator(minHeight: 2),
            if (c.connectionState == ConnectionState.done && !c.hasError && child == null)
              const _Card(child: Text('Your child is not linked to your login yet. Please ask the school office to add your email as the parent email on your child\'s record.')),
            if (child != null && child.classId.isEmpty)
              const _Card(child: Text('Your child has no class yet. Please ask the school office.')),
            if (child != null && child.classId.isNotEmpty) ...[
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _pick(true),
                            icon: const Icon(Icons.event, size: 18),
                            label: Text(_from == null ? 'From' : 'From ${LeaveService.dateKey(_from!)}'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _pick(false),
                            icon: const Icon(Icons.event, size: 18),
                            label: Text(_to == null ? 'To' : 'To ${LeaveService.dateKey(_to!)}'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(controller: _reason, maxLength: 500, maxLines: 3, decoration: const InputDecoration(labelText: 'Reason')),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: _sending ? null : () => _send(child),
                        child: const Text('Send request'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text('Your requests', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.navy)),
              const SizedBox(height: 8),
              StreamBuilder<List<LeaveRequest>>(
                stream: _requests,
                builder: (context, snap) {
                  if (snap.hasError) return _Card(child: Text('Could not load requests: ${AuthService.friendly(snap.error!)}'));
                  if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
                  if (snap.data!.isEmpty) return const _Card(child: Text('No leave requests yet.'));
                  return Column(
                    children: [
                      for (final r in snap.data!)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _Card(
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(r.from == r.to ? r.from : '${r.from} to ${r.to} (${r.days} days)',
                                          style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                                      Text(r.reason, style: const TextStyle(color: AppColors.muted)),
                                      if (r.decidedByName.isNotEmpty)
                                        Text('${_leaveLabel(r.status)} by ${r.decidedByName}${r.teacherNote.isEmpty ? '' : ': ${r.teacherNote}'}',
                                            style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                                    ],
                                  ),
                                ),
                                Chip(
                                  label: Text(_leaveLabel(r.status)),
                                  labelStyle: TextStyle(color: _leaveColor(r.status), fontWeight: FontWeight.w700),
                                ),
                                if (r.status == LeaveService.pending)
                                  IconButton(tooltip: 'Cancel request', icon: const Icon(Icons.close), onPressed: () => _cancel(child, r)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------ 13. BOOK MEETING

class _MeetingPage extends StatefulWidget {
  const _MeetingPage();

  @override
  State<_MeetingPage> createState() => _MeetingPageState();
}

class _MeetingPageState extends State<_MeetingPage> {
  final Future<LinkedChild?> _child = ParentLinkService.myChild();
  Future<List<ChatContact>>? _teachers;
  Stream<List<Meeting>>? _mine;
  ChatContact? _teacher;
  Stream<List<MeetingSlot>>? _open;

  void _pickTeacher(LinkedChild child, ChatContact? t) => setState(() {
        _teacher = t;
        _open = t == null ? null : MeetingService.watchOpenSlots(child.schoolId, t.teacherUid);
      });

  Future<void> _book(LinkedChild child, MeetingSlot slot) async {
    final topic = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Book with ${slot.teacherName}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(slot.when),
            TextField(controller: topic, maxLength: 300, maxLines: 2, decoration: const InputDecoration(labelText: 'What would you like to discuss?')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Book')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await MeetingService.book(child.schoolId, slot,
          studentUid: child.uid, studentName: child.name, classId: child.classId, topic: topic.text);
      ActivityLog.log('Booked a meeting', detail: '${slot.teacherName} · ${slot.when}');
      if (mounted) _demo(context, 'Meeting requested. ${slot.teacherName} will confirm it.');
    } catch (e) {
      if (mounted) _demo(context, 'Could not book this slot. Someone may have just booked it. (${AuthService.friendly(e)})');
    }
  }

  Future<void> _cancel(LinkedChild child, Meeting m) async {
    try {
      await MeetingService.cancel(child.schoolId, m);
      ActivityLog.log('Cancelled a meeting', detail: '${m.teacherName} · ${m.when}');
    } catch (e) {
      if (mounted) _demo(context, AuthService.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LinkedChild?>(
      future: _child,
      builder: (context, c) {
        final child = c.data;
        if (child != null && child.classId.isNotEmpty) {
          _teachers ??= ChatService.parentContacts(child.schoolId, child.uid, child.name, child.classId);
          _mine ??= MeetingService.watchForChild(child.schoolId, child.uid);
        }
        return ListView(
          padding: _pad,
          children: [
            _Title('Book meeting', sub: child == null ? 'Meet your child\'s teachers' : 'Meet ${child.name}\'s teachers'),
            if (c.hasError) _Card(child: Text('Could not load: ${AuthService.friendly(c.error!)}')),
            if (c.connectionState != ConnectionState.done) const LinearProgressIndicator(minHeight: 2),
            if (c.connectionState == ConnectionState.done && !c.hasError && child == null)
              const _Card(child: Text('Your child is not linked to your login yet. Please ask the school office to add your email as the parent email on your child\'s record.')),
            if (child != null && child.classId.isEmpty)
              const _Card(child: Text('Your child has no class yet. Please ask the school office.')),
            if (child != null && child.classId.isNotEmpty) ...[
              const Text('Your meetings', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.navy)),
              const SizedBox(height: 8),
              StreamBuilder<List<Meeting>>(
                stream: _mine,
                builder: (context, snap) {
                  if (snap.hasError) return _Card(child: Text('Could not load meetings: ${AuthService.friendly(snap.error!)}'));
                  if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
                  if (snap.data!.isEmpty) return const _Card(child: Text('No meetings booked yet.'));
                  return Column(
                    children: [
                      for (final m in snap.data!)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _Card(
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(m.teacherName, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                                      Text(m.when),
                                      if (m.teacherNote.isNotEmpty)
                                        Text('Teacher: ${m.teacherNote}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                                    ],
                                  ),
                                ),
                                Chip(label: Text(m.status[0].toUpperCase() + m.status.substring(1))),
                                if (m.active)
                                  IconButton(tooltip: 'Cancel meeting', icon: const Icon(Icons.close), onPressed: () => _cancel(child, m)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              const Text('Book a new meeting', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.navy)),
              const SizedBox(height: 8),
              FutureBuilder<List<ChatContact>>(
                future: _teachers,
                builder: (context, t) {
                  if (t.hasError) return _Card(child: Text('Could not load teachers: ${AuthService.friendly(t.error!)}'));
                  if (!t.hasData) return const LinearProgressIndicator(minHeight: 2);
                  if (t.data!.isEmpty) return const _Card(child: Text('No teachers are assigned to your child\'s class yet.'));
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _teacher?.teacherUid,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Teacher'),
                        items: [for (final x in t.data!) DropdownMenuItem(value: x.teacherUid, child: Text(x.label))],
                        onChanged: (v) => _pickTeacher(child, t.data!.where((x) => x.teacherUid == v).firstOrNull),
                      ),
                      const SizedBox(height: 12),
                      if (_open != null)
                        StreamBuilder<List<MeetingSlot>>(
                          stream: _open,
                          builder: (context, snap) {
                            if (snap.hasError) return _Card(child: Text('Could not load free times: ${AuthService.friendly(snap.error!)}'));
                            if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
                            if (snap.data!.isEmpty) return _Card(child: Text('${_teacher!.teacherName} has no free times right now. You can send a message instead.'));
                            return Column(
                              children: [
                                for (final sl in snap.data!)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: _Card(
                                      child: Row(
                                        children: [
                                          const Icon(Icons.event_available, color: AppColors.teal),
                                          const SizedBox(width: 12),
                                          Expanded(child: Text(sl.when, style: const TextStyle(fontWeight: FontWeight.w600))),
                                          FilledButton(onPressed: () => _book(child, sl), child: const Text('Book')),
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
              ),
            ],
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------ 14. TIMETABLE

class _TimetablePage extends StatefulWidget {
  const _TimetablePage();

  @override
  State<_TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends State<_TimetablePage> {
  final Future<LinkedChild?> _child = ParentLinkService.myChild();

  /// Today (Mon to Sat); on Sunday, Monday.
  String _day = TimetableService.days.contains(TimetableService.today()) ? TimetableService.today() : TimetableService.days.first;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LinkedChild?>(
      future: _child,
      builder: (context, c) {
        final child = c.data;
        return ListView(
          padding: _pad,
          children: [
            _Title('Timetable', sub: child == null ? 'Class periods' : '${child.name} · ${TimetableService.labelFor(child.classId)}'),
            if (c.hasError) _Card(child: Text('Could not load the timetable: ${AuthService.friendly(c.error!)}')),
            if (c.connectionState != ConnectionState.done) const LinearProgressIndicator(minHeight: 2),
            if (c.connectionState == ConnectionState.done && !c.hasError && child == null)
              const _Card(child: Text('Your child is not linked to your login yet. Please ask the school office to add your email as the parent email on your child\'s record.')),
            if (child != null && child.classId.isEmpty)
              const _Card(child: Text('Your child has no class yet. Please ask the school office.')),
            if (child != null && child.classId.isNotEmpty) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final d in TimetableService.days)
                    ChoiceChip(
                      label: Text(d == TimetableService.today() ? '$d (today)' : d),
                      selected: d == _day,
                      onSelected: (_) => setState(() => _day = d),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              StreamBuilder<Map<String, List<Period>>>(
                stream: TimetableService.watch(child.schoolId, child.classId),
                builder: (context, snap) {
                  if (snap.hasError) return _Card(child: Text('Could not load the timetable: ${AuthService.friendly(snap.error!)}'));
                  if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
                  final periods = snap.data![_day] ?? const <Period>[];
                  if (periods.isEmpty) return _Card(child: Text('No periods set for $_day yet.'));
                  return Column(
                    children: [
                      for (var i = 0; i < periods.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _Card(
                            delayMs: i * 60,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            child: Row(
                              children: [
                                Text('${periods[i].start}–${periods[i].end}',
                                    style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(periods[i].subject,
                                          style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                                      if (periods[i].teacherName.isNotEmpty)
                                        Text(periods[i].teacherName, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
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
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------ 17. TEACHER REVIEWS

/// What the child's teachers wrote about them.
class _ReviewsPage extends StatefulWidget {
  const _ReviewsPage();

  @override
  State<_ReviewsPage> createState() => _ReviewsPageState();
}

class _ReviewsPageState extends State<_ReviewsPage> {
  final Future<LinkedChild?> _child = ParentLinkService.myChild();
  Stream<List<StudentReview>>? _reviews;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LinkedChild?>(
      future: _child,
      builder: (context, c) {
        final child = c.data;
        if (child != null) _reviews ??= ReviewService.watchForStudent(child.schoolId, child.uid);
        return ListView(
          padding: _pad,
          children: [
            _Title('Teacher reviews', sub: child == null ? 'What the teachers say' : 'What the teachers say about ${child.name}'),
            if (c.hasError) _Card(child: Text('Could not load reviews: ${AuthService.friendly(c.error!)}')),
            if (c.connectionState != ConnectionState.done) const LinearProgressIndicator(minHeight: 2),
            if (c.connectionState == ConnectionState.done && !c.hasError && child == null)
              const _Card(child: Text('Your child is not linked to your login yet. Please ask the school office to add your email as the parent email on your child\'s record.')),
            if (child != null)
              StreamBuilder<List<StudentReview>>(
                stream: _reviews,
                builder: (context, snap) {
                  if (snap.hasError) return _Card(child: Text('Could not load reviews: ${AuthService.friendly(snap.error!)}'));
                  if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
                  final list = snap.data!;
                  if (list.isEmpty) return const _Card(child: Text('No reviews yet. They appear here when a teacher writes one.'));
                  final avg = list.fold<int>(0, (a, r) => a + r.rating) / list.length;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Card(
                        child: Row(
                          children: [
                            Text(avg.toStringAsFixed(1), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.navy)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    for (var i = 1; i <= 5; i++)
                                      Icon(i <= avg.round() ? Icons.star_rounded : Icons.star_outline_rounded, color: AppColors.gold),
                                  ]),
                                  Text('Average of ${list.length} review${list.length == 1 ? '' : 's'}', style: const TextStyle(color: AppColors.muted)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (var i = 0; i < list.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _Card(
                            delayMs: i * 60,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text('${list[i].teacherName} · ${list[i].subject}',
                                          style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                                    ),
                                    for (var s = 1; s <= 5; s++)
                                      Icon(s <= list[i].rating ? Icons.star_rounded : Icons.star_outline_rounded, size: 16, color: AppColors.gold),
                                  ],
                                ),
                                Text(
                                  '${list[i].category}${list[i].createdAt == null ? '' : ' · ${list[i].createdAt!.day}/${list[i].createdAt!.month}/${list[i].createdAt!.year}'}',
                                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                                ),
                                const SizedBox(height: 4),
                                Text(list[i].text),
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

// ------------------------------------------------------------ 15. BUS TRACKING

/// The child's bus (from the child's profile busId), or null.
Future<(String, Bus)?> _childBus() async {
  final c = await ParentLinkService.myChild();
  final busId = '${c?.data['busId'] ?? ''}';
  if (c == null || busId.isEmpty) return null;
  final bus = await BusService.busFor(c.schoolId, busId);
  return bus == null ? null : (c.schoolId, bus);
}

class _BusPage extends StatefulWidget {
  const _BusPage();

  @override
  State<_BusPage> createState() => _BusPageState();
}

class _BusPageState extends State<_BusPage> {
  final _bus = _childBus();
  Stream<BusLocation?>? _loc;

  @override
  Widget build(BuildContext context) => FutureBuilder<(String, Bus)?>(
        future: _bus,
        builder: (context, snap) {
          final sb = snap.data;
          if (sb != null) _loc ??= BusService.watchLocation(sb.$1, sb.$2.id);
          return ListView(
            padding: _pad,
            children: [
              const _Title('Bus tracking', sub: 'Live location while the bus is running'),
              if (snap.hasError) _Card(child: Text('Could not load the bus: ${AuthService.friendly(snap.error!)}')),
              if (snap.connectionState != ConnectionState.done) const LinearProgressIndicator(minHeight: 2),
              if (snap.connectionState == ConnectionState.done && !snap.hasError && sb == null)
                const _Card(child: Text('Your child is not on a school bus. If they should be, please ask the school office.')),
              if (sb != null) ...[
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const Icon(Icons.directions_bus, color: AppColors.teal, size: 28),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(sb.$2.number, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.navy)),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      if (sb.$2.route.isNotEmpty) _InfoRow('Route', sb.$2.route),
                      _InfoRow('Driver', sb.$2.driverName.isEmpty ? 'Not set' : sb.$2.driverName),
                      if (sb.$2.driverPhone.isNotEmpty) _InfoRow('Driver phone', sb.$2.driverPhone),
                      if (sb.$2.attendantName.isNotEmpty) _InfoRow('Bus attendant', sb.$2.attendantName),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                StreamBuilder<BusLocation?>(
                  stream: _loc,
                  builder: (context, l) {
                    if (l.hasError) return _Card(child: Text('Could not load the location: ${AuthService.friendly(l.error!)}'));
                    final loc = l.data;
                    if (loc == null || (loc.lat == 0 && loc.lng == 0)) {
                      return const _Card(child: Text('The bus has not shared its location yet. It shows here once the trip starts.'));
                    }
                    final stale = loc.updatedAt == null || DateTime.now().difference(loc.updatedAt!) > const Duration(minutes: 5);
                    final status = !loc.active
                        ? 'Not running now · last seen ${agoText(loc.updatedAt)}'
                        : (stale ? 'Signal lost · last seen ${agoText(loc.updatedAt)}' : 'Live · updated ${agoText(loc.updatedAt)}'
                            '${loc.speedKmh >= 1 ? ' · ${loc.speedKmh.round()} km/h' : ''}');
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(status,
                            style: TextStyle(
                                fontWeight: FontWeight.w700, color: loc.active && !stale ? AppColors.teal : AppColors.muted)),
                        const SizedBox(height: 8),
                        BusMap(location: loc, height: 360),
                      ],
                    );
                  },
                ),
              ],
            ],
          );
        },
      );
}

/// Home card: the child's bus and whether it is running.
class _HomeBus extends StatefulWidget {
  const _HomeBus();

  @override
  State<_HomeBus> createState() => _HomeBusState();
}

class _HomeBusState extends State<_HomeBus> {
  final _bus = _childBus();
  Stream<BusLocation?>? _loc;

  @override
  Widget build(BuildContext context) => FutureBuilder<(String, Bus)?>(
        future: _bus,
        builder: (context, snap) {
          final sb = snap.data;
          if (sb != null) _loc ??= BusService.watchLocation(sb.$1, sb.$2.id);
          return _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.directions_bus_rounded, color: AppColors.teal, size: 28),
                const SizedBox(height: 8),
                Text(sb?.$2.number ?? 'No bus',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.navy)),
                if (sb == null)
                  const Text('Not on a school bus', style: TextStyle(color: AppColors.muted))
                else
                  StreamBuilder<BusLocation?>(
                    stream: _loc,
                    builder: (context, l) {
                      final loc = l.data;
                      final live = loc != null &&
                          loc.active &&
                          loc.updatedAt != null &&
                          DateTime.now().difference(loc.updatedAt!) < const Duration(minutes: 5);
                      return Text(live ? 'Running now · ${agoText(loc.updatedAt)}' : 'Not running now',
                          style: TextStyle(color: live ? AppColors.teal : AppColors.muted));
                    },
                  ),
              ],
            ),
          );
        },
      );
}

// ------------------------------------------------------------ 16. PROGRESS

/// The child's progress, worked out from attendance, homework and published marks.
Future<Progress?> _childProgress() async {
  final c = await ParentLinkService.myChild();
  if (c == null) return null;
  return ProgressService.load(c.schoolId, c.uid, c.classId);
}

Widget _badgeFor(ProgressBadge b) => switch (b.kind) {
      'attendance' => _Badge(Icons.verified_rounded, b.text, const Color(0xFF16A34A)),
      'homework' => _Badge(Icons.local_fire_department_rounded, b.text, const Color(0xFFF97316)),
      'subject' => _Badge(Icons.emoji_events_rounded, b.text, const Color(0xFFF59E0B)),
      'improving' => _Badge(Icons.trending_up_rounded, b.text, const Color(0xFF2563EB)),
      _ => _Badge(Icons.star_rounded, b.text, const Color(0xFF7C3AED)),
    };

class _ProgressPage extends StatefulWidget {
  const _ProgressPage();

  @override
  State<_ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<_ProgressPage> {
  late Future<Progress?> _p = _childProgress();

  Widget _bar(String label, double? pct, String detail, int i) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _Card(
          delayMs: i * 70,
          child: Row(
            children: [
              SizedBox(width: 110, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: (pct ?? 0) / 100),
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 10,
                      color: AppColors.teal,
                      backgroundColor: AppColors.tealSoft,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 90,
                child: Text(pct == null ? detail : '${pct.round()}%${detail.isEmpty ? '' : ' · $detail'}',
                    textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () async {
          setState(() => _p = _childProgress());
          await _p;
        },
        child: FutureBuilder<Progress?>(
          future: _p,
          builder: (context, snap) {
            final p = snap.data;
            return ListView(
              padding: _pad,
              children: [
                const _Title('Progress', sub: 'From attendance (last 3 months), homework and published marks'),
                if (snap.hasError) _Card(child: Text('Could not load progress: ${AuthService.friendly(snap.error!)}')),
                if (snap.connectionState != ConnectionState.done) const LinearProgressIndicator(minHeight: 2),
                if (snap.connectionState == ConnectionState.done && !snap.hasError && p == null)
                  const _Card(child: Text('Your child is not linked to your login yet.')),
                if (p != null) ...[
                  _bar('Attendance', p.attendancePct, p.attendanceDays == 0 ? 'Not marked' : '', 0),
                  _bar('Homework', p.homeworkPct, p.homeworkTotal == 0 ? 'None yet' : '${p.homeworkDone}/${p.homeworkTotal}', 1),
                  _bar('Marks', p.marksPct, p.marksPct == null ? 'No results' : MarksService.grade(p.marksPct!), 2),
                  const SizedBox(height: 10),
                  const _ChildTestsAndFocus(),
                  const SizedBox(height: 10),
                  const _Title('Badges'),
                  if (p.badges.isEmpty)
                    const _Card(child: Text('No badges yet. They are earned for full attendance, finishing homework and good marks.'))
                  else
                    Wrap(spacing: 10, runSpacing: 10, children: [for (final b in p.badges) _badgeFor(b)]),
                  if (p.subjects.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const _Title('Marks by subject'),
                    for (final (i, e) in p.subjects.entries.indexed) _bar(e.key, e.value, MarksService.grade(e.value), i),
                  ],
                  if (p.terms.length > 1) ...[
                    const SizedBox(height: 20),
                    const _Title('Term by term'),
                    for (final (i, e) in p.terms.entries.indexed) _bar(e.key, e.value, MarksService.grade(e.value), i),
                  ],
                ],
              ],
            );
          },
        ),
      );
}

/// Home "Achievements": the badges the child has earned.
class _HomeBadges extends StatefulWidget {
  const _HomeBadges();

  @override
  State<_HomeBadges> createState() => _HomeBadgesState();
}

class _HomeBadgesState extends State<_HomeBadges> {
  final _p = _childProgress();

  @override
  Widget build(BuildContext context) => FutureBuilder<Progress?>(
        future: _p,
        builder: (context, snap) {
          final badges = snap.data?.badges ?? const <ProgressBadge>[];
          if (snap.connectionState != ConnectionState.done) return const LinearProgressIndicator(minHeight: 2);
          if (badges.isEmpty) {
            return const Text('No badges yet. Keep coming to school and finishing homework!', style: TextStyle(color: AppColors.muted));
          }
          return Wrap(spacing: 10, runSpacing: 10, children: [for (final b in badges) _badgeFor(b)]);
        },
      );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(flex: 5, child: Text(label, style: const TextStyle(color: AppColors.muted))),
          Expanded(flex: 6, child: Text(value, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}


// ------------------------------------------------------------ HOME EXTRAS

/// Pictures chosen for the picture boxes on Home, kept in memory while the app runs.
final Map<String, Uint8List> _slotPhotos = {};

/// A picture box. Tap it to choose a picture. Until then it shows a soft placeholder.
class _PhotoSlot extends StatefulWidget {
  const _PhotoSlot({required this.id, required this.icon, required this.height, this.label});
  final String id;
  final IconData icon;
  final double height;
  final String? label;

  @override
  State<_PhotoSlot> createState() => _PhotoSlotState();
}

class _PhotoSlotState extends State<_PhotoSlot> {
  Future<void> _pick() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() => _slotPhotos[widget.id] = bytes);
  }

  @override
  Widget build(BuildContext context) {
    final photo = _slotPhotos[widget.id];
    return RiseIn(
      child: GestureDetector(
        onTap: _pick,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: widget.height,
            width: double.infinity,
            child: photo != null
                ? Image.memory(photo, fit: BoxFit.cover)
                : DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.white, Color(0xFFBAE6FD)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(widget.icon, size: widget.height * 0.28, color: AppColors.navy2),
                        if (widget.label != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            child: Text(
                              widget.label!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 11, color: AppColors.muted),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Everything shown below the stats on Home.
List<Widget> _homeExtras() {
  return [
    const SizedBox(height: 20),
    const _Title('Event of the week'),
    _PhotoSlot(id: 'event', icon: Icons.celebration_rounded, height: 140, label: 'Add a picture of the event'),
    const SizedBox(height: 8),
    const _HomeNextEvent(),

    const SizedBox(height: 20),
    const _Title('Class moments', sub: 'Tap a box to add a photo'),
    Row(
      children: [
        for (var i = 0; i < 4; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
              child: _PhotoSlot(id: 'class$i', icon: Icons.photo_camera_rounded, height: 96),
            ),
          ),
      ],
    ),

    const SizedBox(height: 20),
    const _Title("Today's classes"),
    const _HomeTodayClasses(),

    const SizedBox(height: 20),
    const _Title('Fees', sub: 'Paid so far'),
    const _FeesPaidCard(),

    const SizedBox(height: 20),
    const _Title('Achievements'),
    const _HomeBadges(),

    const SizedBox(height: 20),
    const _Title('Your teacher'),
    const _HomeTeacher(),

    const SizedBox(height: 20),
    const Row(
      children: [
        Expanded(child: _HomeWeather()),
        SizedBox(width: 12),
        Expanded(child: _HomeBus()),
      ],
    ),
  ];
}

/// Home "Your teacher": the child's class teacher and the latest note a teacher wrote about the child.
class _HomeTeacher extends StatefulWidget {
  const _HomeTeacher();

  @override
  State<_HomeTeacher> createState() => _HomeTeacherState();
}

class _HomeTeacherState extends State<_HomeTeacher> {
  final _child = ParentLinkService.myChild();
  Future<ClassInfo>? _info;
  Stream<List<StudentReview>>? _reviews;

  @override
  Widget build(BuildContext context) => FutureBuilder<LinkedChild?>(
        future: _child,
        builder: (context, c) {
          final child = c.data;
          if (child != null && child.classId.isNotEmpty) {
            _info ??= TimetableService.classInfo(child.schoolId, child.classId);
          }
          if (child != null) _reviews ??= ReviewService.watchForStudent(child.schoolId, child.uid);
          return _Card(
            child: Row(
              children: [
                SizedBox(width: 96, child: _PhotoSlot(id: 'teacher', icon: Icons.person_rounded, height: 96)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FutureBuilder<ClassInfo>(
                        future: _info,
                        builder: (context, i) {
                          final name = i.data?.classTeacherName ?? '';
                          final text = c.connectionState != ConnectionState.done
                              ? ''
                              : child == null
                                  ? 'Your child is not linked yet'
                                  : (i.connectionState != ConnectionState.done && _info != null)
                                      ? ''
                                      : name.isEmpty
                                          ? 'Class teacher not set yet'
                                          : '$name · Class teacher, ${TimetableService.labelFor(child.classId)}';
                          return Text(text, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy));
                        },
                      ),
                      const SizedBox(height: 6),
                      StreamBuilder<List<StudentReview>>(
                        stream: _reviews,
                        builder: (context, r) {
                          final latest = (r.data ?? const <StudentReview>[]).firstOrNull;
                          return Text(
                            latest == null ? 'No notes from teachers yet.' : '"${latest.text}" — ${latest.teacherName}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.muted, fontStyle: FontStyle.italic),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      );
}

/// A small achievement badge.
class _Badge extends StatelessWidget {
  const _Badge(this.icon, this.text, this.color);
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return RiseIn(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 8, offset: const Offset(0, 3))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 6),
            Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.navy)),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ CHILD'S ONLINE TESTS AND FOCUS TIME

/// The child's online test scores (when the teacher has results open) and focus time this week.
class _ChildTestsAndFocus extends StatefulWidget {
  const _ChildTestsAndFocus();

  @override
  State<_ChildTestsAndFocus> createState() => _ChildTestsAndFocusState();
}

typedef _TestRow = ({Quiz quiz, int? score});

class _ChildTestsAndFocusState extends State<_ChildTestsAndFocus> {
  final _child = ParentLinkService.myChild();
  Stream<List<FocusSession>>? _focus;
  Stream<List<_TestRow>>? _tests;

  static Stream<List<_TestRow>> _testRows(LinkedChild c) =>
      QuizService.watchStudentSubmissions(c.schoolId, c.uid).asyncMap((subs) async {
        final rows = <_TestRow>[];
        for (final s in subs.values) {
          final q = await QuizService.quiz(c.schoolId, s.quizId);
          if (q == null) continue;
          final key = q.resultsOpen ? await QuizService.key(c.schoolId, q.id) : null;
          rows.add((quiz: q, score: key == null ? null : QuizService.score(s.answers, key)));
        }
        rows.sort((a, b) => (b.quiz.createdAt ?? DateTime(2000)).compareTo(a.quiz.createdAt ?? DateTime(2000)));
        return rows;
      });

  @override
  Widget build(BuildContext context) => FutureBuilder<LinkedChild?>(
        future: _child,
        builder: (context, snap) {
          final c = snap.data;
          if (c == null) return const SizedBox.shrink();
          _focus ??= FocusService.watch(c.schoolId, c.uid, FocusService.weekStart());
          _tests ??= _testRows(c);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StreamBuilder<List<FocusSession>>(
                stream: _focus,
                builder: (context, f) {
                  final list = f.data ?? const <FocusSession>[];
                  final mins = list.fold<int>(0, (a, s) => a + s.minutes);
                  return _Card(
                    child: Row(
                      children: [
                        const Icon(Icons.timer_outlined, color: Color(0xFF7C3AED)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            f.hasError
                                ? 'Could not load focus time'
                                : !f.hasData
                                    ? 'Focus this week: loading...'
                                    : 'Focus this week: $mins minutes in ${list.length} session${list.length == 1 ? '' : 's'}',
                            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              const _Title('Online tests'),
              StreamBuilder<List<_TestRow>>(
                stream: _tests,
                builder: (context, t) {
                  if (t.hasError) return _Card(child: Text('Could not load tests: ${AuthService.friendly(t.error!)}'));
                  if (!t.hasData) return const LinearProgressIndicator(minHeight: 2);
                  if (t.data!.isEmpty) return const _Card(child: Text('No online tests sent yet.'));
                  return Column(
                    children: [
                      for (final r in t.data!)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _Card(
                            child: Row(
                              children: [
                                const Icon(Icons.quiz_outlined, color: AppColors.teal),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(r.quiz.title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                                      Text('${r.quiz.subject} · ${r.quiz.teacherName}', style: const TextStyle(color: AppColors.muted)),
                                    ],
                                  ),
                                ),
                                Text(
                                  r.score == null ? 'Result not shared yet' : '${r.score} / ${r.quiz.questions.length}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: r.score == null ? AppColors.muted : AppColors.navy,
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

/// Home weather card: the current weather in the school's city (Open-Meteo).
class _HomeWeather extends StatefulWidget {
  const _HomeWeather();

  @override
  State<_HomeWeather> createState() => _HomeWeatherState();
}

class _HomeWeatherState extends State<_HomeWeather> {
  late final Future<Weather?> _weather = _load();

  static Future<Weather?> _load() async {
    final schoolId = AuthService.profile?.schoolId;
    if (schoolId == null) return null;
    return WeatherService.current(await WeatherService.schoolCity(schoolId));
  }

  static IconData _icon(Weather w) => switch (w.code) {
        0 => w.isDay ? Icons.wb_sunny_rounded : Icons.nightlight_round,
        1 || 2 || 3 => Icons.cloud_rounded,
        45 || 48 => Icons.foggy,
        >= 95 => Icons.thunderstorm_rounded,
        >= 71 && <= 86 && != 80 && != 81 && != 82 => Icons.ac_unit_rounded,
        _ => Icons.water_drop_rounded,
      };

  @override
  Widget build(BuildContext context) => FutureBuilder<Weather?>(
        future: _weather,
        builder: (context, snap) {
          final w = snap.data;
          final loading = snap.connectionState != ConnectionState.done;
          return _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(w == null ? Icons.wb_cloudy_outlined : _icon(w), color: const Color(0xFFF59E0B), size: 28),
                const SizedBox(height: 8),
                Text(
                  w == null ? (loading ? '...' : '--') : '${w.tempC.round()}°C',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.navy),
                ),
                Text(
                  w != null
                      ? '${w.text} · ${w.city}'
                      : loading
                          ? 'Loading weather'
                          : snap.hasError
                              ? 'Weather not available'
                              : 'School city not set',
                  style: const TextStyle(color: AppColors.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          );
        },
      );
}

/// Home "Event of the week": the next upcoming school or class event, live.
class _HomeNextEvent extends StatefulWidget {
  const _HomeNextEvent();

  @override
  State<_HomeNextEvent> createState() => _HomeNextEventState();
}

class _HomeNextEventState extends State<_HomeNextEvent> {
  final _stream = _parentEvents();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<SchoolEvent>>(
        stream: _stream,
        builder: (context, snap) {
          final events = [for (final e in snap.data ?? const <SchoolEvent>[]) if (!e.isExam) e];
          final text = snap.hasError
              ? 'Could not load events'
              : !snap.hasData
                  ? ''
                  : events.isEmpty
                      ? 'No upcoming events'
                      : '${events.first.title} \u00B7 ${shortDate(events.first.date)}';
          return _Card(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(Icons.event_rounded, color: AppColors.navy2),
                const SizedBox(width: 10),
                Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy))),
              ],
            ),
          );
        },
      );
}

/// Home "Today's classes": the child's periods for today from the class timetable, live.
class _HomeTodayClasses extends StatefulWidget {
  const _HomeTodayClasses();

  @override
  State<_HomeTodayClasses> createState() => _HomeTodayClassesState();
}

class _HomeTodayClassesState extends State<_HomeTodayClasses> {
  final Future<LinkedChild?> _child = ParentLinkService.myChild();
  Stream<Map<String, List<Period>>>? _week;

  @override
  Widget build(BuildContext context) => FutureBuilder<LinkedChild?>(
        future: _child,
        builder: (context, c) {
          final child = c.data;
          if (child != null && child.classId.isNotEmpty) _week ??= TimetableService.watch(child.schoolId, child.classId);
          return _Card(
            child: StreamBuilder<Map<String, List<Period>>>(
              stream: _week,
              builder: (context, snap) {
                if (c.connectionState != ConnectionState.done) return const SizedBox(height: 40);
                if (child == null) return const Text('Your child is not linked yet.', style: TextStyle(color: AppColors.muted));
                if (snap.hasError) return Text('Could not load the timetable: ${AuthService.friendly(snap.error!)}');
                if (!snap.hasData) return const SizedBox(height: 40);
                final today = snap.data![TimetableService.today()] ?? const <Period>[];
                if (today.isEmpty) return const Text('No classes today.', style: TextStyle(color: AppColors.muted));
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final p in today)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.start, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                            Text(p.subject, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          );
        },
      );
}
