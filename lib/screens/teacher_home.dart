import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../services/activity_log.dart';
import '../theme.dart';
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
  _Section('Message parents', Icons.chat_bubble_outline_rounded),
  _Section('Student reviews', Icons.star_rounded),
];

// ----- Sample class data (replace with the real backend) -----
const _className = 'Class 8 B';
const _subject = 'Maths';

const _students = ['Sample Student', 'Student 2', 'Student 3', 'Student 4', 'Student 5', 'Student 6'];

final Map<String, bool> _present = {for (final s in _students) s: true};

final Map<String, int> _marks = {
  'Sample Student': 84,
  'Student 2': 76,
  'Student 3': 91,
  'Student 4': 68,
  'Student 5': 79,
  'Student 6': 88,
};

final List<Map<String, String>> _homework = [
  {'task': 'Chapter 4: exercises 4.1 to 4.3', 'due': 'Tomorrow'},
];

const _timetable = [
  ['09:00', 'Maths · Class 8 B'],
  ['10:30', 'Maths · Class 7 A'],
  ['12:15', 'Maths · Class 8 C'],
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

  void _go(int i) {
    setState(() => _tab = i);
    ActivityLog.log('Opened ${_sections[i].label}');
  }

  @override
  void initState() {
    super.initState();
    ActivityLog.log('Signed in');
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
  const _TopBar({this.onMenu});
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
                Text('TEACHER', style: TextStyle(fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700, color: AppColors.teal)),
              ],
            ),
          ),
          const CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.navy2,
            child: Text('T', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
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
    final presentCount = _present.values.where((v) => v).length;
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
              child: const Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.gold,
                    child: Text('T', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                  ),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Good morning,', style: TextStyle(color: Colors.white70, fontSize: 14)),
                        Text('Teacher', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                        SizedBox(height: 2),
                        Text('$_subject · $_className', style: TextStyle(color: Colors.white70, fontSize: 13)),
                      ],
                    ),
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
          crossAxisCount: MediaQuery.sizeOf(context).width >= 800 ? 4 : 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 2.0,
          children: [
            _stat(Icons.how_to_reg_rounded, const Color(0xFF16A34A),
                CountUp(value: presentCount.toDouble(), format: (v) => '${v.round()}/${_present.length}', style: _statStyle), 'Students present today', 0),
            _stat(Icons.menu_book_rounded, const Color(0xFFF97316),
                CountUp(value: _homework.length.toDouble(), format: (v) => '${v.round()}', style: _statStyle), 'Homework posted', 80),
            _stat(Icons.edit_note_rounded, const Color(0xFF7C3AED),
                CountUp(value: _marks.length.toDouble(), format: (v) => '${v.round()}', style: _statStyle), 'Students with marks', 160),
            _stat(Icons.schedule_rounded, const Color(0xFF0891B2),
                const Text('09:00', style: _statStyle), 'Next class', 240),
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

class _ClassAttendancePage extends StatefulWidget {
  const _ClassAttendancePage();

  @override
  State<_ClassAttendancePage> createState() => _ClassAttendancePageState();
}

class _ClassAttendancePageState extends State<_ClassAttendancePage> {
  @override
  Widget build(BuildContext context) {
    final present = _present.values.where((v) => v).length;
    return ListView(
      padding: _pad,
      children: [
        _Title('Class attendance', sub: '$_className · today'),
        _Card(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Column(children: [
                Text('$present', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.teal)),
                const Text('Present', style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ]),
              Column(children: [
                Text('${_present.length - present}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.danger)),
                const Text('Absent', style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...List.generate(_students.length, (i) {
          final name = _students[i];
          final here = _present[name]!;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Card(
              delayMs: i * 60,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                activeThumbColor: AppColors.teal,
                title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                subtitle: Text(here ? 'Present' : 'Absent', style: TextStyle(color: here ? AppColors.teal : AppColors.danger)),
                value: here,
                onChanged: (v) {
                  setState(() => _present[name] = v);
                  ActivityLog.log('Marked ${v ? 'present' : 'absent'}', detail: '$name · $_className');
                },
              ),
            ),
          );
        }),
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
  Future<void> _post() async {
    final task = TextEditingController();
    final due = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Post homework'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: task, maxLines: 2, decoration: const InputDecoration(labelText: 'Task')),
            const SizedBox(height: 8),
            TextField(controller: due, decoration: const InputDecoration(labelText: 'Due (for example, Friday)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Post')),
        ],
      ),
    );
    if (ok == true && task.text.trim().isNotEmpty) {
      setState(() => _homework.insert(0, {'task': task.text.trim(), 'due': due.text.trim().isEmpty ? 'Not set' : due.text.trim()}));
      ActivityLog.log('Posted homework', detail: '${task.text.trim()} · due ${due.text.trim().isEmpty ? 'not set' : due.text.trim()}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: _pad,
      children: [
        const _Title('Homework', sub: 'Posted to parents and students'),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _post,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Post homework'),
          ),
        ),
        const SizedBox(height: 12),
        ...List.generate(_homework.length, (i) {
          final h = _homework[i];
          return Padding(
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
                        Text(h['task']!, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                        Text('Due: ${h['due']}', style: const TextStyle(color: AppColors.muted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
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
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: _pad,
      children: [
        const _Title('Marks', sub: 'Maths test 1 (out of 100)'),
        ...List.generate(_students.length, (i) {
          final name = _students[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Card(
              delayMs: i * 60,
              child: Row(
                children: [
                  Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy))),
                  SizedBox(
                    width: 90,
                    child: TextFormField(
                      initialValue: '${_marks[name] ?? ''}',
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), hintText: '0-100'),
                      onChanged: (v) {
                        final n = int.tryParse(v);
                        if (n != null && n >= 0 && n <= 100) _marks[name] = n;
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: () {
              ActivityLog.log('Saved marks', detail: _marks.entries.map((e) => '${e.key} ${e.value}').join(', '));
              _demo(context, 'Marks saved (demo)');
            },
            child: const Text('Save marks'),
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ 5. TIMETABLE

class _TimetablePage extends StatelessWidget {
  const _TimetablePage();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: _pad,
      children: [
        const _Title('Timetable', sub: 'Your classes today'),
        ...List.generate(_timetable.length, (i) {
          final p = _timetable[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Card(
              delayMs: i * 60,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Text(p[0], style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 16),
                  Expanded(child: Text(p[1], style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy))),
                ],
              ),
            ),
          );
        }),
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
  final _msg = TextEditingController();
  String _to = _students.first;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: _pad,
      children: [
        const _Title('Message parents', sub: 'Send a note to a student\'s parent'),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _to,
                decoration: const InputDecoration(labelText: 'Student'),
                items: _students.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                onChanged: (v) => setState(() => _to = v ?? _to),
              ),
              const SizedBox(height: 12),
              TextField(controller: _msg, maxLines: 4, decoration: const InputDecoration(labelText: 'Message to the parent')),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () {
                    ActivityLog.log('Messaged a parent', detail: 'Parent of $_to: ${_msg.text.trim()}');
                    _demo(context, 'Message sent to the parent of $_to (demo)');
                    _msg.clear();
                  },
                  child: const Text('Send message'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ 7. STUDENT REVIEWS

/// The name the school uses for this teacher in reviews.
const _teacherReviewName = 'Mr. Ravi (Maths)';

class _StudentReviewsPage extends StatelessWidget {
  const _StudentReviewsPage();

  @override
  Widget build(BuildContext context) {
    final mine = reviews.where((r) => r.targetType == 'Teacher' && r.target == _teacherReviewName).toList();
    final shown = mine.where((r) => r.approved).toList();
    final waiting = mine.length - shown.length;
    final average = shown.isEmpty ? 0 : shown.fold<int>(0, (a, r) => a + r.rating) / shown.length;

    return ListView(
      padding: _pad,
      children: [
        const _Title('Student reviews', sub: 'What students say about your classes'),
        _Card(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Column(
                children: [
                  Text(average.toStringAsFixed(1),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.teal)),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      5,
                      (s) => Icon(s < average.round() ? Icons.star : Icons.star_border, color: AppColors.gold, size: 16),
                    ),
                  ),
                  const Text('Average rating', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ],
              ),
              Column(
                children: [
                  Text('${shown.length}',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.navy)),
                  const Text('Reviews shown', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ],
              ),
              Column(
                children: [
                  Text('$waiting',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFFF59E0B))),
                  const Text('Waiting for school check', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...List.generate(shown.length, (i) {
          final r = shown[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Card(
              delayMs: i * 70,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: List.generate(
                      5,
                      (s) => Icon(s < r.rating ? Icons.star : Icons.star_border, color: AppColors.gold, size: 18),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('"${r.comment}"', style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  const Text('Posted by a student (name hidden)', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

// ------------------------------------------------------------ TEACHER HOME EXTRAS

/// Everything shown below the stats on the teacher Home. [onOpen] jumps to a section.
List<Widget> _teacherExtras(BuildContext context, void Function(int) onOpen) {
  final latest = reviews.where((r) => r.targetType == 'Teacher' && r.target == _teacherReviewName && r.approved).toList();
  final maxMark = _marks.values.fold<int>(1, (a, m) => m > a ? m : a);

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
        _quick(Icons.chat_bubble_outline_rounded, 'Message parents', const Color(0xFFDB2777), () => onOpen(5)),
      ],
    ),

    const SizedBox(height: 20),
    const _Title('To do today'),
    _Card(
      child: Column(
        children: [
          _todo(Icons.how_to_reg_rounded, 'Check class attendance', 'Class 8 B · 6 students', () => onOpen(1)),
          const Divider(height: 18),
          _todo(Icons.menu_book_rounded, 'Check homework submitted', '1 task posted', () => onOpen(2)),
          const Divider(height: 18),
          _todo(Icons.edit_note_rounded, 'Enter Maths test 1 marks', 'Out of 100', () => onOpen(3)),
        ],
      ),
    ),

    const SizedBox(height: 20),
    const _Title('Class performance', sub: 'Maths test 1 marks'),
    _Card(
      child: SizedBox(
        height: 150,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final e in _marks.entries)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text('${e.value}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.navy)),
                      const SizedBox(height: 4),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: e.value / maxMark),
                        duration: const Duration(milliseconds: 800),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, _) => Container(
                          height: 100 * v,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [AppColors.teal, AppColors.navy2], begin: Alignment.bottomCenter, end: Alignment.topCenter),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        e.key.split(' ').first,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ),

    const SizedBox(height: 20),
    const _Title('Upcoming', sub: 'Tests and events'),
    _Card(
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: Colors.white,
            child: Icon(Icons.event_note_rounded, color: Color(0xFF4F46E5)),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Maths unit test 1', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                Text('5 Dec 2026 · 09:30', style: TextStyle(color: AppColors.muted)),
              ],
            ),
          ),
          FilledButton(onPressed: () => onOpen(3), child: const Text('Marks')),
        ],
      ),
    ),

    const SizedBox(height: 20),
    const _Title('Latest student review', sub: 'Shown after the school check'),
    _Card(
      child: latest.isEmpty
          ? const Text('No approved reviews yet.', style: TextStyle(color: AppColors.muted))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: List.generate(
                    5,
                    (s) => Icon(s < latest.first.rating ? Icons.star : Icons.star_border, color: AppColors.gold, size: 18),
                  ),
                ),
                const SizedBox(height: 6),
                Text('"${latest.first.comment}"', style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                TextButton(onPressed: () => onOpen(6), child: const Text('See all reviews')),
              ],
            ),
    ),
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
