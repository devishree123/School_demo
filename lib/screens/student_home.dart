import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../services/activity_log.dart';
import 'student_extras.dart';
import '../theme.dart';
import '../widgets/tilt_card.dart';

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
  _StudentSection('AI insights', Icons.insights_outlined),
  _StudentSection('Review', Icons.rate_review_outlined),
  _StudentSection('Tests', Icons.quiz_outlined),
];

class _StudentHomeState extends State<StudentHome> {
  int _tab = 0;

  void _go(int i) {
    setState(() => _tab = i);
    ActivityLog.log('Opened ${_studentSections[i].label}');
  }

  @override
  void initState() {
    super.initState();
    ActivityLog.log('Signed in');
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
      const _AiTab(),
      const _RateTab(),
      const StudentTestsTab(),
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
  const _StudentTopBar({this.onMenu});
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
            child: const Icon(Icons.school, color: Colors.white),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('School Platform', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.navy)),
                Text('STUDENT APP', style: TextStyle(fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700, color: AppColors.teal)),
              ],
            ),
          ),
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

class _AiTab extends StatelessWidget {
  const _AiTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Your weekly insights', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        const Text('Generated from your homework, tests and attendance. Sample text in this demo.', style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 12),
        ...aiInsights.map((t) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TiltCard(
                color: AppColors.goldSoft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.auto_awesome, color: AppColors.gold),
                    const SizedBox(width: 12),
                    Expanded(child: Text(t)),
                  ],
                ),
              ),
            )),
      ],
    );
  }
}

class _RateTab extends StatefulWidget {
  const _RateTab();

  @override
  State<_RateTab> createState() => _RateTabState();
}

class _RateTabState extends State<_RateTab> {
  String _type = 'Teacher';
  final _name = TextEditingController();
  final _comment = TextEditingController();
  int _stars = 0;

  void _submit() {
    if (_name.text.trim().isEmpty || _stars == 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add a name and a star rating.')));
      return;
    }
    reviews.add(ReviewItem(
      target: _name.text.trim(),
      targetType: _type,
      rating: _stars,
      comment: _comment.text.trim(),
    ));
    ActivityLog.log('Submitted a review', detail: '$_type · ${_name.text.trim()} · $_stars stars');
    setState(() {
      _name.clear();
      _comment.clear();
      _stars = 0;
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Thank you. Your review is checked by the school before it is shown.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Rate teachers, staff and the school admin', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        const Text('Your name is never shown to the person you review.', style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 14),
        TiltCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Who are you rating?'),
                items: const ['Teacher', 'Staff', 'School admin']
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (v) => setState(() => _type = v ?? _type),
              ),
              const SizedBox(height: 12),
              TextField(controller: _name, decoration: const InputDecoration(labelText: 'Name (for example, Mr. Ravi, Maths)')),
              const SizedBox(height: 12),
              Row(
                children: List.generate(5, (i) => IconButton(
                      onPressed: () => setState(() => _stars = i + 1),
                      icon: Icon(i < _stars ? Icons.star : Icons.star_border, color: AppColors.gold, size: 30),
                    )),
              ),
              TextField(
                controller: _comment,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'What went well, and what could be better?'),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: _submit, child: const Text('Submit review')),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
