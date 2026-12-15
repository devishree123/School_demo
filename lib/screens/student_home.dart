import 'package:flutter/material.dart';

import '../services/activity_log.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import 'student_extras.dart';
import '../theme.dart';
import '../widgets/school_brand_widgets.dart';
import '../widgets/notifications_view.dart';

class StudentHome extends StatefulWidget {
  const StudentHome({super.key});

  @override
  State<StudentHome> createState() => _StudentHomeState();
}

// Same frame as the parent app: top bar, vertical section list (side on wide
// screens, drawer on phones), and the same background.
const _pink = Color(0xFFBAE6FD);        // sky 200
const _pinkSelected = Color(0xFF7DD3FC); // sky 300

class _StudentSection {
  const _StudentSection(this.label, this.icon);
  final String label;
  final IconData icon;
}

const _studentSections = <_StudentSection>[
  _StudentSection('Home', Icons.home_rounded),
  _StudentSection('Classes', Icons.class_outlined),
  _StudentSection('Homework', Icons.assignment_outlined),
  _StudentSection('My marks', Icons.bar_chart_rounded),
  _StudentSection('Timetable', Icons.schedule_rounded),
  _StudentSection('Attendance', Icons.event_available_rounded),
  _StudentSection('Events & exams', Icons.event_note_rounded),
  _StudentSection('Focus & badges', Icons.timer_outlined),
  _StudentSection('Study tips', Icons.insights_outlined),
  _StudentSection('Review', Icons.rate_review_outlined),
  _StudentSection('Tests', Icons.quiz_outlined),
  _StudentSection('Alerts', Icons.notifications_rounded),
  _StudentSection('Messages', Icons.chat_bubble_outline_rounded),
];

const _alertsTab = 11;

class _StudentHomeState extends State<StudentHome> {
  int _tab = 0;

  void _go(int i) {
    setState(() => _tab = i);
    ActivityLog.log('Opened ${_studentSections[i].label}');
  }

  NotificationHub? _hub;

  /// Opens a section by its label (used by alerts).
  void _openSection(String label) {
    final i = _studentSections.indexWhere((s) => s.label == label);
    if (i >= 0) _go(i);
  }

  @override
  void initState() {
    super.initState();
    ActivityLog.log('Signed in');
    final schoolId = AuthService.profile?.schoolId;
    final classId = studentClassId();
    if (schoolId != null) {
      _hub = NotificationHub(
        schoolId: schoolId,
        classIds: Future.value([if (classId != null) NotificationService.studentsOf(classId)]),
      )..onNew = (n) {
          if (mounted) showNewAlert(context, n, _openSection);
        };
    }
  }

  @override
  void dispose() {
    _hub?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      StudentDashboardTab(onOpen: _go),
      const _ClassroomTab(),
      const StudentHomeworkTab(),
      const StudentMarksTab(),
      const StudentTimetableTab(),
      const StudentAttendanceTab(),
      const StudentEventsTab(),
      const StudentFocusTab(),
      const StudentInsightsTab(),
      const StudentReviewTab(),
      const StudentTestsTab(),
      ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Alerts', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.navy)),
          const Text('New homework, marks, tests and events for your class', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 12),
          AlertList(hub: _hub, onOpen: _openSection),
        ],
      ),
      const StudentMessagesTab(),
    ];
    final wide = MediaQuery.sizeOf(context).width >= 800;

    return Scaffold(
      backgroundColor: AppColors.bg,
      drawer: wide
          ? null
          : Drawer(
              child: SafeArea(
                child: _StudentSideList(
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
              builder: (ctx) => _StudentTopBar(
                onMenu: wide ? null : () => Scaffold.of(ctx).openDrawer(),
                bell: AlertBell(hub: _hub, onTap: () => _go(_alertsTab)),
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  if (wide)
                    SizedBox(
                      width: 230,
                      child: _StudentSideList(selected: _tab, onSelect: _go),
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
                      child: KeyedSubtree(key: ValueKey(_tab), child: pages[_tab]),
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

class _StudentTopBar extends StatelessWidget {
  const _StudentTopBar({this.onMenu, this.bell});
  final VoidCallback? onMenu;
  final Widget? bell;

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
                const Text('STUDENT APP', style: TextStyle(fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700, color: AppColors.teal)),
              ],
            ),
          ),
          ?bell,
        ],
      ),
    );
  }
}

class _StudentSideList extends StatelessWidget {
  const _StudentSideList({required this.selected, required this.onSelect});
  final int selected;
  final void Function(int) onSelect;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      itemCount: _studentSections.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final s = _studentSections[i];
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

class _ClassroomTab extends StatelessWidget {
  const _ClassroomTab();

  @override
  Widget build(BuildContext context) => const StudentClassesTab();
}
