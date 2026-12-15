import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/bus_service.dart';
import '../services/class_setup_service.dart';
import '../services/event_service.dart';
import '../services/fee_service.dart';
import '../services/onboarding.dart';
import '../services/parent_link_service.dart';
import '../services/staff_service.dart';
import '../services/activity_log.dart';
import '../services/teacher_review_service.dart';
import '../services/timetable_service.dart';
import '../services/school_brand.dart';
import '../theme.dart';
import '../widgets/school_brand_widgets.dart';
import '../widgets/events_view.dart';
import '../widgets/motion.dart';
import 'activity_screen.dart';
import 'bulk_import_dialog.dart';
import 'reports_page.dart';
import 'school_profile.dart';

part 'admin_staff.dart';

const _pad = EdgeInsets.fromLTRB(16, 12, 16, 24);

// Same box colours as the parent app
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
  _Section('Students', Icons.school_rounded),
  _Section('People & logins', Icons.manage_accounts_rounded),
  _Section('Staff', Icons.groups_rounded),
  _Section('Staff attendance', Icons.how_to_reg_rounded),
  _Section('Leave approvals', Icons.event_busy_rounded),
  _Section('Payroll', Icons.payments_rounded),
  _Section('Reviews', Icons.star_rounded),
  _Section('Activity', Icons.timeline_rounded),
  _Section('Classes & teachers', Icons.class_rounded),
  _Section('Events & exams', Icons.event_note_rounded),
  _Section('Fees', Icons.currency_rupee_rounded),
  _Section('Buses', Icons.directions_bus_rounded),
  _Section('School profile', Icons.badge_rounded),
  _Section('Reports', Icons.summarize_rounded),
];

class AdminHome extends StatefulWidget {
  const AdminHome({super.key});

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  int _tab = 0;

  void _go(int i) => setState(() => _tab = i);

  Widget _page() {
    switch (_tab) {
      case 0:
        return const _AdminDashboard();
      case 1:
        return const _StudentsPage();
      case 2:
        return const _PeoplePage();
      case 3:
        return const _StaffPage();
      case 4:
        return const _StaffAttendancePage();
      case 5:
        return const _LeavePage();
      case 6:
        return const _PayrollPage();
      case 7:
        return const _ReviewsPage();
      case 9:
        return const _ClassesPage();
      case 10:
        return const _EventsPage();
      case 11:
        return const _FeesPage();
      case 12:
        return const _BusesPage();
      case 13:
        return const SchoolProfilePage();
      case 14:
        return const ReportsPage();
      default:
        return ActivityFeed(schoolId: AuthService.profile?.schoolId);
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
              builder: (ctx) => _LeaveBadge(
                builder: (pending) => _TopBar(
                  badgeCount: pending,
                  onBell: () => _go(5),
                  onMenu: wide ? null : () => Scaffold.of(ctx).openDrawer(),
                ),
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
                      child: KeyedSubtree(
                        key: ValueKey(_tab),
                        child: _page(),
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
  const _TopBar({required this.badgeCount, required this.onBell, this.onMenu});
  final int badgeCount;
  final VoidCallback onBell;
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
                const Text('SCHOOL ADMIN', style: TextStyle(fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700, color: AppColors.teal)),
              ],
            ),
          ),
          IconButton(
            onPressed: onBell,
            icon: Badge(
              label: Text('$badgeCount'),
              isLabelVisible: badgeCount > 0,
              child: const Icon(Icons.notifications_none_rounded, color: AppColors.navy),
            ),
          ),
          const CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.navy2,
            child: Text('SA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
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

/// Light blue box used across the admin app. Each box rises into place.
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

/// Coloured pill for a status word.
class _Pill extends StatelessWidget {
  const _Pill(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

// ------------------------------------------------------------ HOME

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return 'SA';
  return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
}

class _AdminDashboard extends StatelessWidget {
  const _AdminDashboard();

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
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.gold,
                    child: Text(_initials(AuthService.profile?.name ?? ''),
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Welcome,', style: TextStyle(color: Colors.white70, fontSize: 14)),
                        Text((AuthService.profile?.name ?? '').trim().isEmpty ? 'School admin' : AuthService.profile!.name.trim(),
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        const Text('Staff, leave, payroll and reviews', style: TextStyle(color: Colors.white70, fontSize: 13)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const _SetupChecklist(),
        const _NeedsAttention(),
        const SizedBox(height: 14),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: MediaQuery.sizeOf(context).width >= 800 ? 4 : 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 2.0,
          children: [
            _stat(Icons.school_rounded, const Color(0xFF2563EB),
                const _LiveStudentCount(), 'Students studying', 0),
            _stat(Icons.groups_rounded, const Color(0xFF0891B2),
                const _StaffPresentStat(style: _statStyle), 'Staff present today', 0),
            _stat(Icons.event_busy_rounded, const Color(0xFFF59E0B),
                const _LeavePendingStat(style: _statStyle), 'Leave requests pending', 80),
            _stat(Icons.payments_rounded, const Color(0xFF16A34A),
                const _PayrollStat(style: _statStyle), 'Payroll this month', 160),
            _stat(Icons.star_rounded, const Color(0xFF7C3AED),
                const _ReviewsWaiting(style: _statStyle), 'Reviews to check', 240),
          ],
        ),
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

// ------------------------------------------------------------ STUDENTS

/// Students of the signed-in school, live from the database.
Stream<QuerySnapshot<Map<String, dynamic>>> _studentStream() =>
    AuthService.members(AuthService.profile!.schoolId!).where('role', isEqualTo: Roles.student).snapshots();

class _LiveStudentCount extends StatelessWidget {
  const _LiveStudentCount();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _studentStream(),
      builder: (context, snap) {
        final n = snap.data?.docs.length ?? 0;
        return CountUp(value: n.toDouble(), format: (v) => '${v.round()}', style: _AdminDashboard._statStyle);
      },
    );
  }
}

class _StudentsPage extends StatelessWidget {
  const _StudentsPage();

  int _classNo(String c) => int.tryParse(c.replaceAll(RegExp('[^0-9]'), '')) ?? 999;

  @override
  Widget build(BuildContext context) {
    const head = TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _studentStream(),
      builder: (context, snap) {
        if (snap.hasError) {
          return ListView(padding: _pad, children: [Text(AuthService.friendly(snap.error!))]);
        }
        final docs = snap.data?.docs ?? [];
        // count students per class and section
        final counts = <String, Map<String, int>>{};
        for (final d in docs) {
          final m = d.data();
          final rawClass = ((m['className'] ?? '') as String).trim();
          final rawSec = ((m['section'] ?? '') as String).trim();
          final c = rawClass.isEmpty ? 'No class' : rawClass;
          final sec = rawSec.isEmpty ? '-' : rawSec.toUpperCase();
          final bySection = counts.putIfAbsent(c, () => <String, int>{});
          bySection[sec] = (bySection[sec] ?? 0) + 1;
        }
        final classes = counts.keys.toList()..sort((x, y) => _classNo(x).compareTo(_classNo(y)));

        return ListView(
          padding: _pad,
          children: [
            const _Title('Students', sub: 'How many students study in each class and section'),
            _Card(
              child: Row(
                children: [
                  const Icon(Icons.school_rounded, color: AppColors.navy),
                  const SizedBox(width: 12),
                  const Expanded(child: Text('Total students', style: head)),
                  Text('${docs.length}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.navy)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (docs.isEmpty)
              const _Card(child: Text('No students added yet. Add them in "People & logins".'))
            else
              _Card(
                padding: const EdgeInsets.all(4),
                child: Table(
                  columnWidths: const {0: FlexColumnWidth(2)},
                  children: [
                    const TableRow(children: [
                      Padding(padding: EdgeInsets.all(12), child: Text('Class', style: head)),
                      Padding(padding: EdgeInsets.all(12), child: Text('Section', style: head, textAlign: TextAlign.center)),
                      Padding(padding: EdgeInsets.all(12), child: Text('Students', style: head, textAlign: TextAlign.center)),
                    ]),
                    for (final c in classes)
                      for (final sec in (counts[c]!.keys.toList()..sort()))
                        TableRow(children: [
                          Padding(padding: const EdgeInsets.all(12), child: Text(c, style: const TextStyle(color: AppColors.navy))),
                          Padding(padding: const EdgeInsets.all(12), child: Text(sec, textAlign: TextAlign.center)),
                          Padding(padding: const EdgeInsets.all(12), child: Text('${counts[c]![sec]}', style: head, textAlign: TextAlign.center)),
                        ]),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------ PEOPLE & LOGINS

class _PeoplePage extends StatefulWidget {
  const _PeoplePage();

  @override
  State<_PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<_PeoplePage> {
  /// The school's code: students type it when they sign in.
  late final Future<String> _schoolCode = AuthService.schoolCode(AuthService.profile!.schoolId!);
  String get _schoolId => AuthService.profile!.schoolId!;

  /// The folder that is open (student, teacher or parent); null shows the three folders.
  String? _open;

  static const _folders = <(String role, String title, IconData icon)>[
    (Roles.student, 'Students App', Icons.school_rounded),
    (Roles.teacher, 'Teachers App', Icons.co_present_rounded),
    (Roles.parent, 'Parents App', Icons.family_restroom_rounded),
    (Roles.driver, 'Bus drivers', Icons.directions_bus_rounded),
  ];

  /// Keeps the backend links in step after anyone is added, changed or removed:
  /// parents <-> children (ParentLinkService) and classes <-> students <-> teachers (ClassSetupService).
  /// The change itself is already saved, so a failure here is ignored; it is redone on the next change.
  Future<void> _syncPeople() async {
    try {
      await ParentLinkService.linkSchool(_schoolId);
    } catch (_) {}
    try {
      await ClassSetupService.syncSchool(_schoolId);
    } catch (_) {}
  }

  /// Edit a person's details. A student's name and roll number are part of their login, so they stay fixed.
  Future<void> _edit(Map<String, dynamic> m) async {
    final isStudent = m['role'] == Roles.student;
    final hasLogin = m['hasLogin'] == true;
    final name = TextEditingController(text: '${m['name'] ?? ''}');
    final className = TextEditingController(text: '${m['className'] ?? ''}');
    final section = TextEditingController(text: '${m['section'] ?? ''}');
    final age = TextEditingController(text: '${m['age'] ?? ''}');
    String? blood = _bloodGroups.contains(m['bloodGroup']) ? '${m['bloodGroup']}' : null;
    final parentName = TextEditingController(text: '${m['parentName'] ?? ''}');
    final parentEmail = TextEditingController(text: '${m['parentEmail'] ?? ''}');
    String? error;
    bool busy = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('Edit ${m['name']}'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
             child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isStudent && hasLogin)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: _pink, borderRadius: BorderRadius.circular(12)),
                    child: SelectableText(
                      'Student login\nFull name: ${m['name']}\nRoll number: ${m['rollNo'] ?? ''}\nPIN: set by you when added (kept secret)',
                      style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w600, height: 1.5),
                    ),
                  ),
                TextField(
                  controller: name,
                  enabled: !(isStudent && hasLogin),
                  decoration: InputDecoration(
                      labelText: 'Full name', helperText: isStudent && hasLogin ? 'Fixed: the student signs in with this name' : null),
                ),
                if (isStudent) ...[
                  TextField(controller: className, decoration: const InputDecoration(labelText: 'Class * (for example Class 8)')),
                  TextField(controller: section, decoration: const InputDecoration(labelText: 'Section * (for example B)')),
                  ..._studentDetailFields(age, blood, (v) => setD(() => blood = v), parentName, parentEmail),
                ],
                if (error != null)
                  Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: AppColors.danger))),
              ],
             ),
            ),
          ),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (name.text.trim().isEmpty) {
                        setD(() => error = 'Fill the name.');
                        return;
                      }
                      final detailError = isStudent
                          ? Onboarding.studentProblem(
                              name: name.text,
                              rollNo: '${m['rollNo'] ?? ''}',
                              className: className.text,
                              section: section.text,
                              parentName: parentName.text,
                              parentEmail: parentEmail.text,
                              age: age.text,
                              bloodGroup: blood ?? '',
                            )
                          : null;
                      if (detailError != null) {
                        setD(() => error = detailError);
                        return;
                      }
                      setD(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final changes = <String, dynamic>{
                          'name': name.text.trim(),
                          if (isStudent) 'className': className.text.trim(),
                          if (isStudent) 'section': section.text.trim().toUpperCase(),
                          if (isStudent) ..._studentDetails(age.text, blood, parentName.text, parentEmail.text),
                        };
                        final batch = AuthService.db.batch();
                        batch.update(AuthService.members(_schoolId).doc('${m['_id']}'), changes);
                        if (hasLogin) batch.update(AuthService.db.collection('users').doc('${m['_id']}'), changes);
                        await batch.commit();
                        await _syncPeople();
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        setD(() {
                          busy = false;
                          error = AuthService.friendly(e);
                        });
                      }
                    },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  /// Removes the person and blocks their sign-in.
  Future<void> _delete(Map<String, dynamic> m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${m['name']}?'),
        content: const Text('They are removed from the school and can no longer sign in. This cannot be undone.'),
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
      final batch = AuthService.db.batch();
      batch.delete(AuthService.members(_schoolId).doc('${m['_id']}'));
      if (m['hasLogin'] == true) batch.delete(AuthService.db.collection('users').doc('${m['_id']}'));
      await batch.commit();
      await _syncPeople();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AuthService.friendly(e))));
    }
  }

  /// Gives an existing student (added with a name only) a Login ID and password.
  Future<void> _giveLogin(Map<String, dynamic> m) async {
    final roll = TextEditingController(text: '${m['rollNo'] ?? ''}');
    final pin = TextEditingController();
    String? error;
    bool busy = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('Create login for ${m['name']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: roll, decoration: const InputDecoration(labelText: 'Roll number')),
              TextField(
                controller: pin,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Student PIN (4 to 8 digits, kept secret)'),
              ),
              if (error != null)
                Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: AppColors.danger))),
            ],
          ),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (roll.text.trim().isEmpty || !RegExp(r'^\d{4,8}$').hasMatch(pin.text.trim())) {
                        setD(() => error = 'Enter the roll number and a PIN of 4 to 8 digits.');
                        return;
                      }
                      setD(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final loginEmail = AuthService.studentEmail('${m['name']}', roll.text);
                        final uid = await AuthService.createLogin(loginEmail, AuthService.studentPassword(pin.text));
                        final data = <String, dynamic>{
                          'role': Roles.student,
                          'schoolId': _schoolId,
                          'name': m['name'],
                          'email': loginEmail,
                          'hasLogin': true,
                          'rollNo': roll.text.trim(),
                          'className': m['className'] ?? '',
                          'section': m['section'] ?? '',
                          'age': m['age'],
                          'bloodGroup': m['bloodGroup'] ?? '',
                          'parentName': m['parentName'] ?? '',
                          'parentEmail': m['parentEmail'] ?? '',
                        };
                        final batch = AuthService.db.batch();
                        batch.set(AuthService.db.collection('users').doc(uid), data);
                        batch.set(AuthService.members(_schoolId).doc(uid), {...data, 'createdAt': FieldValue.serverTimestamp()});
                        batch.delete(AuthService.members(_schoolId).doc('${m['_id']}'));
                        await batch.commit();
                        await _syncPeople();
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text('${m['name']} signs in with Full name "${m['name']}", Roll number "${roll.text.trim()}" and the PIN you set.'),
                            duration: const Duration(seconds: 10),
                          ));
                        }
                      } catch (e) {
                        setD(() {
                          busy = false;
                          error = AuthService.friendly(e);
                        });
                      }
                    },
              child: const Text('Create login'),
            ),
          ],
        ),
      ),
    );
  }

  static const _bloodGroups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

  /// Age, blood group, parent's name and parent's email inputs for a student.
  List<Widget> _studentDetailFields(
    TextEditingController age,
    String? blood,
    ValueChanged<String?> onBlood,
    TextEditingController parentName,
    TextEditingController parentEmail,
  ) =>
      [
        TextField(controller: age, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Age (optional)')),
        DropdownButtonFormField<String>(
          initialValue: blood,
          decoration: const InputDecoration(labelText: 'Blood group (optional)'),
          items: [for (final b in _bloodGroups) DropdownMenuItem(value: b, child: Text(b))],
          onChanged: onBlood,
        ),
        TextField(controller: parentName, decoration: const InputDecoration(labelText: "Parent's name *")),
        TextField(
          controller: parentEmail,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: "Parent's email *"),
        ),
      ];

  Map<String, dynamic> _studentDetails(String age, String? blood, String parentName, String parentEmail) => {
        'age': int.tryParse(age.trim()),
        'bloodGroup': blood ?? '',
        'parentName': parentName.trim(),
        'parentEmail': parentEmail.trim().toLowerCase(),
      };

  void _info(String title, String text) => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );

  Future<void> _add(String role) async {
    final isStudent = role == Roles.student;
    final isTeacher = role == Roles.teacher;
    final isParent = role == Roles.parent;
    SchoolContext ctx;
    try {
      ctx = await Onboarding.load(_schoolId);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AuthService.friendly(e))));
      return;
    }
    if (!mounted) return;
    // A teacher needs a class and a parent needs a child, so those must exist first.
    if (isTeacher && ctx.classes.isEmpty) {
      _info('Add a class first', 'A teacher must be given a class and a subject. There are no classes yet: add students (a class is made for them) or create a class under Classes & teachers.');
      return;
    }
    if (isParent && ctx.students.isEmpty) {
      _info('Add students first', 'A parent must be linked to a child. There are no students yet.');
      return;
    }

    final name = TextEditingController();
    final email = TextEditingController();
    final password = TextEditingController();
    final roll = TextEditingController();
    final pin = TextEditingController();
    final className = TextEditingController();
    final section = TextEditingController();
    final age = TextEditingController();
    String? blood;
    final parentName = TextEditingController();
    final parentEmail = TextEditingController();
    final subject = TextEditingController();
    String? classId;
    String? childUid;
    bool inCharge = false;
    String? error;
    bool busy = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx2) => StatefulBuilder(
        builder: (ctx2, setD) {
          Future<void> save() async {
            // Everything the app needs is required, so nobody is added without a class, a parent or a child.
            String? problem;
            if (name.text.trim().isEmpty) {
              problem = 'Fill the full name.';
            } else if (isStudent) {
              problem = Onboarding.studentProblem(
                name: name.text,
                rollNo: roll.text,
                className: className.text,
                section: section.text,
                parentName: parentName.text,
                parentEmail: parentEmail.text,
                age: age.text,
                bloodGroup: blood ?? '',
              );
              if (problem == null && !RegExp(r'^\d{4,8}$').hasMatch(pin.text.trim())) problem = 'Fill a PIN of 4 to 8 digits.';
            } else {
              if (!Onboarding.isEmail(email.text)) {
                problem = 'Fill a valid email.';
              } else if (password.text.length < 6) {
                problem = 'The password must be 6 or more characters.';
              } else if (isTeacher) {
                problem = Onboarding.teacherSlotProblem(ctx.classes.where((c) => c.id == classId).firstOrNull, subject.text);
              } else if (isParent) {
                problem = Onboarding.childLinkProblem(ctx, childUid, email.text);
              }
            }
            if (problem != null) {
              setD(() => error = problem);
              return;
            }
            setD(() {
              busy = true;
              error = null;
            });
            try {
              String loginEmail = email.text.trim();
              String loginPassword = password.text;
              if (isStudent) {
                loginEmail = AuthService.studentEmail(name.text, roll.text);
                loginPassword = AuthService.studentPassword(pin.text);
              }
              final uid = await AuthService.createLogin(loginEmail, loginPassword);
              final data = <String, dynamic>{
                'role': role,
                'schoolId': _schoolId,
                'name': name.text.trim(),
                'email': loginEmail,
                'hasLogin': true,
                if (isStudent) 'rollNo': roll.text.trim(),
                if (isStudent) 'className': className.text.trim(),
                if (isStudent) 'section': section.text.trim().toUpperCase(),
                if (isStudent) ..._studentDetails(age.text, blood, parentName.text, parentEmail.text),
              };
              final batch = AuthService.db.batch();
              batch.set(AuthService.db.collection('users').doc(uid), data);
              batch.set(AuthService.members(_schoolId).doc(uid), {...data, 'createdAt': FieldValue.serverTimestamp()});
              await batch.commit();
              // The class and subject of a teacher, and the child of a parent, are saved with the person.
              if (isTeacher) await Onboarding.assignTeacher(_schoolId, uid, classId!, subject.text, inCharge: inCharge);
              if (isParent) await Onboarding.linkChild(_schoolId, childUid!, name.text, loginEmail);
              await _syncPeople();
              if (ctx2.mounted) Navigator.pop(ctx2);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(isStudent
                      ? '${name.text.trim()} added. They sign in with Full name "${name.text.trim()}", Roll number "${roll.text.trim()}" and the PIN you set.'
                      : '${Roles.label(role)} added. Give $loginEmail the temporary password to sign in.'),
                  duration: const Duration(seconds: 12),
                ));
              }
            } catch (e) {
              setD(() {
                busy = false;
                error = AuthService.friendly(e);
              });
            }
          }

          return AlertDialog(
            title: Text('Add ${Roles.label(role).toLowerCase()}'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('* must be filled', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                    ),
                    TextField(controller: name, decoration: const InputDecoration(labelText: 'Full name *')),
                    if (!isStudent) ...[
                      TextField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(labelText: 'Email *'),
                      ),
                      TextField(
                        controller: password,
                        decoration: const InputDecoration(labelText: 'Temporary password * (6 or more characters)'),
                      ),
                    ],
                    if (isTeacher) ...[
                      DropdownButtonFormField<String>(
                        initialValue: classId,
                        decoration: const InputDecoration(labelText: 'Class *'),
                        items: [for (final c in ctx.classes) DropdownMenuItem(value: c.id, child: Text(c.label))],
                        onChanged: (v) => setD(() => classId = v),
                      ),
                      TextField(controller: subject, decoration: const InputDecoration(labelText: 'Subject * (for example Maths)')),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: inCharge,
                        onChanged: (v) => setD(() => inCharge = v ?? false),
                        title: const Text('Class teacher (in charge) of this class'),
                      ),
                    ],
                    if (isParent)
                      DropdownButtonFormField<String>(
                        initialValue: childUid,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: "Parent's child *"),
                        items: [
                          for (final k in ctx.students)
                            DropdownMenuItem(
                              value: k.uid,
                              child: Text('${k.name} · ${k.classLabel.isEmpty ? 'no class' : k.classLabel} · Roll ${k.rollNo}', overflow: TextOverflow.ellipsis),
                            ),
                        ],
                        onChanged: (v) => setD(() => childUid = v),
                      ),
                    if (isStudent) ...[
                      TextField(controller: roll, decoration: const InputDecoration(labelText: 'Roll number *')),
                      TextField(
                        controller: pin,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Student PIN * (4 to 8 digits, kept secret)'),
                      ),
                      TextField(controller: className, decoration: const InputDecoration(labelText: 'Class * (for example Class 8)')),
                      TextField(controller: section, decoration: const InputDecoration(labelText: 'Section * (for example B)')),
                      ..._studentDetailFields(age, blood, (v) => setD(() => blood = v), parentName, parentEmail),
                    ],
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(error!, style: const TextStyle(color: AppColors.danger)),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: busy ? null : () => Navigator.pop(ctx2), child: const Text('Cancel')),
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

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: AuthService.members(_schoolId).snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        final open = _open;
        final folder = open == null ? null : _folders.firstWhere((f) => f.$1 == open);

        // ---- inside one folder: its people and an Add button for that role only
        if (folder != null) {
          final people = docs.map((d) => {...d.data(), '_id': d.id}).where((m) => m['role'] == open).toList()
            ..sort((a, b) => '${a['name']}'.toLowerCase().compareTo('${b['name']}'.toLowerCase()));
          return ListView(
            padding: _pad,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _open = null),
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('People & logins'),
                ),
              ),
              _Title(folder.$2, sub: '${people.length} in this folder'),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _add(open!),
                      icon: const Icon(Icons.person_add_alt_1_rounded),
                      label: Text('Add ${Roles.label(folder.$1).toLowerCase()}'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final code = await _schoolCode;
                        if (!context.mounted) return;
                        await showBulkImport(
                        context,
                        role: open!,
                        schoolId: _schoolId,
                        schoolCode: code,
                        existingEmails: {
                          for (final d in docs) '${d.data()['email'] ?? ''}'.toLowerCase(),
                        }..remove(''),
                        onDone: _syncPeople,
                        );
                      },
                      icon: const Icon(Icons.upload_file_rounded),
                      label: const Text('Import from Excel'),
                    ),
                    TextButton.icon(
                      onPressed: () => downloadImportTemplate(context, open!),
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('Download template'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (snap.hasError) Text(AuthService.friendly(snap.error!)),
              if (!snap.hasData && !snap.hasError) const Center(child: CircularProgressIndicator()),
              if (snap.hasData && people.isEmpty) const _Card(child: Text('Nobody added yet.')),
              for (final m in people)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _Card(
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: Colors.white,
                          child: Text('${m['name'] ?? ''}'.isEmpty ? '?' : '${m['name']}'.substring(0, 1).toUpperCase(),
                              style: const TextStyle(color: AppColors.teal, fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${m['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                              Text(
                                [
                                  if (open == Roles.student && '${m['className'] ?? ''}'.isNotEmpty)
                                    '${m['className']} ${m['section'] ?? ''}'.trim(),
                                  if ('${m['rollNo'] ?? ''}'.isNotEmpty) 'Roll ${m['rollNo']}',
                                  '${m['email'] ?? ''}'.isEmpty
                                      ? 'no login'
                                      : AuthService.isLoginId('${m['email']}')
                                          ? 'signs in with name + roll no'
                                          : '${m['email']}',
                                ].join(' · '),
                                style: const TextStyle(color: AppColors.muted),
                              ),
                              if (open == Roles.student) _StudentDetailsLine(m),
                            ],
                          ),
                        ),
                        if (open == Roles.student && '${m['email'] ?? ''}'.isEmpty)
                          TextButton(onPressed: () => _giveLogin(m), child: const Text('Create login')),
                        IconButton(
                          tooltip: 'Edit',
                          icon: const Icon(Icons.edit_rounded, color: AppColors.navy),
                          onPressed: () => _edit(m),
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          icon: const Icon(Icons.delete_rounded, color: AppColors.danger),
                          onPressed: () => _delete(m),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        }

        // ---- the three folders
        int count(String role) => docs.where((d) => d.data()['role'] == role).length;
        return ListView(
          padding: _pad,
          children: [
            const _Title('People & logins', sub: 'Open a folder to see and add students, teachers, parents and bus drivers'),
            if (snap.hasError) Text(AuthService.friendly(snap.error!)),
            if (!snap.hasData && !snap.hasError) const Center(child: CircularProgressIndicator()),
            for (final f in _folders)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => setState(() => _open = f.$1),
                  child: _Card(
                    child: Row(
                      children: [
                        CircleAvatar(backgroundColor: Colors.white, child: Icon(f.$3, color: AppColors.teal)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(f.$2, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                              Text('${count(f.$1)} user(s)', style: const TextStyle(color: AppColors.muted)),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: AppColors.navy),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------ REVIEWS

class _ReviewsPage extends StatefulWidget {
  const _ReviewsPage();

  @override
  State<_ReviewsPage> createState() => _ReviewsPageState();
}

class _ReviewsPageState extends State<_ReviewsPage> {
  final _schoolId = AuthService.profile?.schoolId;
  late final _stream = _schoolId == null ? null : TeacherReviewService.watchAll(_schoolId!);

  Future<void> _decide(TeacherReview r, bool approve) async {
    try {
      approve ? await TeacherReviewService.approve(_schoolId!, r) : await TeacherReviewService.reject(_schoolId!, r);
      ActivityLog.log(approve ? 'Approved a review' : 'Rejected a review', detail: r.teacherName);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save: ${AuthService.friendly(e)}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: _pad,
      children: [
        const _Title('Reviews', sub: "Students' reviews of teachers. A teacher sees one only after you approve it, without the student's name."),
        if (_stream == null)
          const Text('Your school is not set.', style: TextStyle(color: AppColors.muted))
        else
          StreamBuilder<List<TeacherReview>>(
            stream: _stream,
            builder: (context, snap) {
              if (snap.hasError) return Text('Could not load: ${snap.error}', style: const TextStyle(color: Colors.red));
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final list = snap.data!;
              if (list.isEmpty) return const Text('No reviews yet.', style: TextStyle(color: AppColors.muted));
              return Column(
                children: [
                  for (var i = 0; i < list.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _Card(
                        delayMs: i < 8 ? i * 70 : 0,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text('${list[i].teacherName} · ${list[i].subject}',
                                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                                ),
                                switch (list[i].status) {
                                  'approved' => const _Pill('Approved', Color(0xFF16A34A)),
                                  'rejected' => const _Pill('Rejected', Color(0xFFDC2626)),
                                  _ => const _Pill('Waiting', Color(0xFFF59E0B)),
                                },
                              ],
                            ),
                            Row(children: List.generate(5, (s) => Icon(s < list[i].rating ? Icons.star : Icons.star_border, color: AppColors.gold, size: 18))),
                            const SizedBox(height: 4),
                            if (list[i].text.isNotEmpty) Text('"${list[i].text}"', style: const TextStyle(color: AppColors.muted)),
                            Text('By ${list[i].studentName} · ${TimetableService.labelFor(list[i].classId)} (not shown to the teacher)',
                                style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Wrap(
                                spacing: 8,
                                children: [
                                  if (list[i].status != 'rejected')
                                    OutlinedButton(onPressed: () => _decide(list[i], false), child: Text(list[i].status == 'approved' ? 'Take down' : 'Reject')),
                                  if (list[i].status != 'approved')
                                    FilledButton(onPressed: () => _decide(list[i], true), child: const Text('Approve')),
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
  }
}

/// Home stat: reviews waiting for the admin.
class _ReviewsWaiting extends StatefulWidget {
  const _ReviewsWaiting({required this.style});
  final TextStyle style;

  @override
  State<_ReviewsWaiting> createState() => _ReviewsWaitingState();
}

class _ReviewsWaitingState extends State<_ReviewsWaiting> {
  final _schoolId = AuthService.profile?.schoolId;
  late final _stream = _schoolId == null ? null : TeacherReviewService.watchAll(_schoolId!);

  @override
  Widget build(BuildContext context) => StreamBuilder<List<TeacherReview>>(
        stream: _stream,
        builder: (context, snap) => CountUp(
          value: (snap.data?.where((r) => r.status == 'pending').length ?? 0).toDouble(),
          format: (v) => '${v.round()}',
          style: widget.style,
        ),
      );
}

/// Second line on a student's card: age, blood group and parent's details.
class _StudentDetailsLine extends StatelessWidget {
  const _StudentDetailsLine(this.m);
  final Map<String, dynamic> m;

  @override
  Widget build(BuildContext context) {
    final parts = [
      if (m['age'] != null && '${m['age']}'.isNotEmpty) 'Age ${m['age']}',
      if ('${m['bloodGroup'] ?? ''}'.isNotEmpty) 'Blood ${m['bloodGroup']}',
      if ('${m['parentName'] ?? ''}'.isNotEmpty) 'Parent: ${m['parentName']}',
      if ('${m['parentEmail'] ?? ''}'.isNotEmpty) '${m['parentEmail']}',
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(parts.join(' · '), style: const TextStyle(color: AppColors.teal, fontSize: 12.5, fontWeight: FontWeight.w600)),
    );
  }
}

// ------------------------------------------------------------ CLASSES & TEACHERS

/// Who teaches which subject in which class, and each class's in-charge.
/// Every change goes through ClassSetupService, which keeps teachers' profiles in step.
class _ClassesPage extends StatefulWidget {
  const _ClassesPage();

  @override
  State<_ClassesPage> createState() => _ClassesPageState();
}

class _ClassesPageState extends State<_ClassesPage> {
  String get _schoolId => AuthService.profile!.schoolId!;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _classes =
      AuthService.db.collection('schools').doc(_schoolId).collection('classes').snapshots();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _teachers =
      AuthService.members(_schoolId).where('role', isEqualTo: Roles.teacher).snapshots();
  bool _busy = false;

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// Runs a change, then says what is still missing.
  Future<void> _run(Future<void> Function() change, String done) async {
    setState(() => _busy = true);
    try {
      await change();
      final r = await ClassSetupService.syncSchool(_schoolId);
      final gaps = [
        if (r.unassignedTeachers.isNotEmpty) 'No class yet: ${r.unassignedTeachers.join(', ')}',
        if (r.classesWithoutInCharge.isNotEmpty) 'No class teacher: ${r.classesWithoutInCharge.map(TimetableService.labelFor).join(', ')}',
      ];
      if (mounted) _say([done, ...gaps].join('  ·  '));
    } catch (e) {
      if (mounted) _say(AuthService.friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addClass() async {
    final name = TextEditingController(text: 'Class ');
    final section = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add a class'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Class (e.g. Class 7)')),
            TextField(controller: section, decoration: const InputDecoration(labelText: 'Section (e.g. B)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
        ],
      ),
    );
    if (ok != true || name.text.trim().length < 2 || section.text.trim().isEmpty) return;
    await _run(() => ClassSetupService.ensureClass(_schoolId, name.text.trim(), section.text.trim()), 'Class added');
  }

  Future<void> _editSubject(String classId, Map<String, String> teachers, {String? subject, String? teacherUid}) async {
    final name = TextEditingController(text: subject ?? '');
    var who = teacherUid ?? teachers.keys.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(subject == null ? 'Add a subject to ${TimetableService.labelFor(classId)}' : 'Change teacher for $subject'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: name, enabled: subject == null, decoration: const InputDecoration(labelText: 'Subject (e.g. Mathematics)')),
                DropdownButtonFormField<String>(
                  initialValue: who,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Teacher'),
                  items: [for (final e in teachers.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                  onChanged: (v) => setD(() => who = v ?? who),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    await _run(() => ClassSetupService.assignSubject(_schoolId, classId, name.text.trim(), who),
        '${name.text.trim()} in ${TimetableService.labelFor(classId)}: ${teachers[who]}');
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _teachers,
      builder: (context, t) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _classes,
        builder: (context, c) {
          final err = t.error ?? c.error;
          final teachers = <String, String>{
            for (final d in (t.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])) d.id: '${d.data()['name'] ?? d.id}',
          };
          final sortedTeachers = Map.fromEntries(teachers.entries.toList()..sort((a, b) => a.value.compareTo(b.value)));
          final classes = [...(c.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])]..sort((a, b) => a.id.compareTo(b.id));
          final assigned = <String>{
            for (final cl in classes) ...[
              '${cl.data()['classTeacherUid'] ?? ''}',
              for (final s in (cl.data()['subjects'] as List<dynamic>? ?? const [])) if (s is Map) '${s['teacherUid']}',
            ],
          };
          final idle = [for (final e in sortedTeachers.entries) if (!assigned.contains(e.key)) e.value];
          return ListView(
            padding: _pad,
            children: [
              const _Title('Classes & teachers', sub: 'Who teaches which subject, and each class\'s class teacher'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _run(() async {}, 'Everything is in step'),
                    icon: const Icon(Icons.sync, size: 18),
                    label: const Text('Check and sync'),
                  ),
                  FilledButton.icon(onPressed: _busy ? null : _addClass, icon: const Icon(Icons.add, size: 18), label: const Text('Add class')),
                ],
              ),
              const SizedBox(height: 12),
              if (_busy) const LinearProgressIndicator(minHeight: 2),
              if (err != null) _Card(child: Text('Could not load: ${AuthService.friendly(err)}')),
              if (!t.hasData || !c.hasData) const LinearProgressIndicator(minHeight: 2),
              if (idle.isNotEmpty) ...[
                _Card(child: Text('Teachers with no class yet: ${idle.join(', ')}', style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600))),
                const SizedBox(height: 12),
              ],
              if (t.hasData && c.hasData && classes.isEmpty) const _Card(child: Text('No classes yet. Tap "Add class".')),
              for (final cl in classes) ...[
                _classCard(cl.id, cl.data(), sortedTeachers),
                const SizedBox(height: 12),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _classCard(String classId, Map<String, dynamic> d, Map<String, String> teachers) {
    final subjects = [for (final s in (d['subjects'] as List<dynamic>? ?? const [])) if (s is Map) s]
      ..sort((a, b) => '${a['subject']}'.compareTo('${b['subject']}'));
    final inCharge = '${d['classTeacherUid'] ?? ''}';
    final students = (d['studentUids'] as List<dynamic>? ?? const []).length;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(TimetableService.labelFor(classId),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.navy)),
              ),
              Text('$students student${students == 1 ? '' : 's'}', style: const TextStyle(color: AppColors.muted)),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: teachers.containsKey(inCharge) ? inCharge : '',
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Class teacher (in-charge)'),
            items: [
              const DropdownMenuItem(value: '', child: Text('None')),
              for (final e in teachers.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: _busy
                ? null
                : (v) => _run(() => ClassSetupService.setClassTeacher(_schoolId, classId, v ?? ''),
                    v == null || v.isEmpty ? 'Class teacher removed' : '${teachers[v]} is now class teacher of ${TimetableService.labelFor(classId)}'),
          ),
          const SizedBox(height: 8),
          if (subjects.isEmpty) const Text('No subjects yet.', style: TextStyle(color: AppColors.muted)),
          for (final s in subjects)
            Row(
              children: [
                Expanded(child: Text('${s['subject']}', style: const TextStyle(fontWeight: FontWeight.w600))),
                Expanded(child: Text(teachers['${s['teacherUid']}'] ?? '${s['teacherName'] ?? ''}')),
                IconButton(
                  tooltip: 'Change teacher',
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: _busy || teachers.isEmpty
                      ? null
                      : () => _editSubject(classId, teachers, subject: '${s['subject']}', teacherUid: teachers.containsKey('${s['teacherUid']}') ? '${s['teacherUid']}' : null),
                ),
                IconButton(
                  tooltip: 'Remove subject',
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: _busy ? null : () => _run(() => ClassSetupService.removeSubject(_schoolId, classId, '${s['subject']}'), '${s['subject']} removed'),
                ),
              ],
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _busy || teachers.isEmpty ? null : () => _editSubject(classId, teachers),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add subject'),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ EVENTS & EXAMS

/// The admin plans school-wide events and exams (or for one class). Parents are alerted.
class _EventsPage extends StatefulWidget {
  const _EventsPage();

  @override
  State<_EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<_EventsPage> {
  String get _schoolId => AuthService.profile!.schoolId!;
  late final _stream = EventService.watchAll(_schoolId);

  Future<void> _add() async {
    final classes = await AuthService.db.collection('schools').doc(_schoolId).collection('classes').get();
    final ids = [for (final c in classes.docs) c.id]..sort();
    if (!mounted) return;
    await showAddEventDialog(context, schoolId: _schoolId, audiences: ids, allowSchool: true, initialKind: EventService.event);
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          const Text('Events & exams', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.navy)),
          const Text('Shown to parents and teachers. Parents are alerted when you add one.', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add_rounded), label: const Text('Add event or exam')),
          ),
          const SizedBox(height: 12),
          EventList(stream: _stream, schoolId: _schoolId, canDelete: (_) => true),
        ],
      );
}

// ------------------------------------------------------------ FEES

/// The admin sets fees (whole school or one class) and records payments taken at the office.
class _FeesPage extends StatefulWidget {
  const _FeesPage();

  @override
  State<_FeesPage> createState() => _FeesPageState();
}

class _FeesPageState extends State<_FeesPage> {
  String get _schoolId => AuthService.profile!.schoolId!;
  late final _fees = FeeService.watchAll(_schoolId);
  FeeItem? _open;

  Future<List<String>> _classIds() async {
    final c = await AuthService.db.collection('schools').doc(_schoolId).collection('classes').get();
    return [for (final d in c.docs) d.id]..sort();
  }

  Future<void> _add() async {
    final classes = await _classIds();
    if (!mounted) return;
    final title = TextEditingController();
    final amount = TextEditingController();
    final term = TextEditingController();
    var audience = FeeService.wholeSchool;
    var due = DateTime.now().add(const Duration(days: 14));
    String? error;
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setS) => AlertDialog(
          title: const Text('Add fee'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: title, maxLength: 120, decoration: const InputDecoration(labelText: 'Fee name (e.g. Term 2 tuition)')),
                TextField(
                  controller: amount,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount (₹)', prefixText: '₹ '),
                ),
                TextField(controller: term, maxLength: 40, decoration: const InputDecoration(labelText: 'Term (optional)')),
                DropdownButtonFormField<String>(
                  initialValue: audience,
                  decoration: const InputDecoration(labelText: 'For'),
                  items: [
                    const DropdownMenuItem(value: FeeService.wholeSchool, child: Text('Whole school')),
                    for (final c in classes) DropdownMenuItem(value: c, child: Text(TimetableService.labelFor(c))),
                  ],
                  onChanged: (v) => setS(() => audience = v ?? audience),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today_rounded, size: 18),
                  label: Text('Due ${EventService.dateKey(due)}'),
                  onPressed: () async {
                    final p = await showDatePicker(
                        context: d, initialDate: due, firstDate: DateTime(2024), lastDate: DateTime.now().add(const Duration(days: 730)));
                    if (p != null) setS(() => due = p);
                  },
                ),
                if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: Colors.red))),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(d), child: const Text('Cancel')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final amt = int.tryParse(amount.text.trim().replaceAll(',', ''));
                      if (title.text.trim().isEmpty || amt == null || amt <= 0) {
                        setS(() => error = 'Enter a fee name and an amount in whole rupees.');
                        return;
                      }
                      setS(() => saving = true);
                      try {
                        await FeeService.addFee(_schoolId,
                            title: title.text, amount: amt, dueDate: EventService.dateKey(due), term: term.text,
                            audience: audience, allClassIds: classes);
                        if (d.mounted) Navigator.pop(d);
                      } catch (e) {
                        setS(() {
                          saving = false;
                          error = 'Could not save: $e';
                        });
                      }
                    },
              child: Text(saving ? 'Saving…' : 'Add fee'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(FeeItem f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete fee?'),
        content: Text('Remove "${f.title}"? Payments already recorded stay on record.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) await FeeService.deleteFee(_schoolId, f.id);
  }

  @override
  Widget build(BuildContext context) {
    if (_open != null) return _FeeStudents(fee: _open!, onBack: () => setState(() => _open = null));
    return ListView(
      padding: _pad,
      children: [
        const Text('Fees', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.navy)),
        const Text('Parents see these and are alerted. Open a fee to record payments taken at the office.',
            style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add_rounded), label: const Text('Add fee')),
        ),
        const SizedBox(height: 12),
        StreamBuilder<List<FeeItem>>(
          stream: _fees,
          builder: (context, snap) {
            if (snap.hasError) return Text('Could not load fees: ${snap.error}', style: const TextStyle(color: Colors.red));
            if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
            if (snap.data!.isEmpty) return const Text('No fees added yet.', style: TextStyle(color: AppColors.muted));
            return Column(
              children: [
                for (final f in snap.data!)
                  Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.grey.shade200)),
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.currency_rupee_rounded)),
                      title: Text(f.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text([
                        '₹${f.amount}',
                        'due ${f.dueDate}',
                        if (f.term.isNotEmpty) f.term,
                        f.audience == FeeService.wholeSchool ? 'Whole school' : TimetableService.labelFor(f.audience),
                      ].join(' · ')),
                      trailing: IconButton(icon: const Icon(Icons.delete_outline_rounded), onPressed: () => _delete(f)),
                      onTap: () => setState(() => _open = f),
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

/// One fee: every student it applies to, paid or not, with "Record payment".
class _FeeStudents extends StatefulWidget {
  const _FeeStudents({required this.fee, required this.onBack});
  final FeeItem fee;
  final VoidCallback onBack;

  @override
  State<_FeeStudents> createState() => _FeeStudentsState();
}

class _FeeStudentsState extends State<_FeeStudents> {
  String get _schoolId => AuthService.profile!.schoolId!;
  late final _payments = FeeService.watchFeePayments(_schoolId, widget.fee.id);

  /// (studentUid, name, rollNo, classId) for the fee's classes.
  late final Future<List<(String, String, String, String)>> _students = () async {
    final col = AuthService.db.collection('schools').doc(_schoolId).collection('classes');
    final docs = widget.fee.audience == FeeService.wholeSchool
        ? (await col.get()).docs
        : [await col.doc(widget.fee.audience).get()];
    final out = <(String, String, String, String)>[];
    for (final d in docs) {
      for (final s in (d.data()?['students'] as List<dynamic>? ?? const [])) {
        if (s is Map<String, dynamic>) out.add(('${s['uid']}', '${s['name'] ?? ''}', '${s['rollNo'] ?? ''}', d.id));
      }
    }
    out.sort((a, b) => a.$4 == b.$4 ? (int.tryParse(a.$3) ?? 0).compareTo(int.tryParse(b.$3) ?? 0) : a.$4.compareTo(b.$4));
    return out;
  }();

  Future<void> _record((String, String, String, String) st) async {
    var method = 'cash';
    final ref = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setS) => AlertDialog(
          title: Text('Record ₹${widget.fee.amount} from ${st.$2}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: method,
                decoration: const InputDecoration(labelText: 'Paid by'),
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('Cash')),
                  DropdownMenuItem(value: 'cheque', child: Text('Cheque')),
                  DropdownMenuItem(value: 'bank', child: Text('Bank transfer')),
                  DropdownMenuItem(value: 'upi', child: Text('UPI at office')),
                ],
                onChanged: (v) => setS(() => method = v ?? method),
              ),
              TextField(controller: ref, maxLength: 100, decoration: const InputDecoration(labelText: 'Reference (cheque no., UTR) optional')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Record payment')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await FeeService.recordCounterPayment(_schoolId, widget.fee,
          studentUid: st.$1, classId: st.$4, method: method, reference: ref.text);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not record: $e')));
    }
  }

  Future<void> _undo((String, String, String, String) st, FeePayment p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Remove payment?'),
        content: Text('Remove receipt ${p.receiptNo} for ${st.$2}? Only do this if it was entered by mistake.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await FeeService.removePayment(_schoolId, widget.fee.id, st.$1);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not remove: $e')));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: _pad,
        children: [
          Row(children: [
            IconButton(onPressed: widget.onBack, icon: const Icon(Icons.arrow_back_rounded)),
            Expanded(
              child: Text('${widget.fee.title} · ₹${widget.fee.amount}',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.navy)),
            ),
          ]),
          FutureBuilder<List<(String, String, String, String)>>(
            future: _students,
            builder: (context, st) => StreamBuilder<Map<String, FeePayment>>(
              stream: _payments,
              builder: (context, pay) {
                if (st.hasError || pay.hasError) {
                  return Text('Could not load: ${st.error ?? pay.error}', style: const TextStyle(color: Colors.red));
                }
                if (!st.hasData || !pay.hasData) return const LinearProgressIndicator(minHeight: 2);
                final students = st.data!;
                final paid = pay.data!;
                final count = students.where((s) => paid.containsKey(s.$1)).length;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$count of ${students.length} paid · ₹${count * widget.fee.amount} collected',
                        style: const TextStyle(color: AppColors.muted)),
                    const SizedBox(height: 8),
                    if (students.isEmpty) const Text('No students in this class yet.'),
                    for (final s in students)
                      Builder(builder: (context) {
                        final p = paid[s.$1];
                        return Card(
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 8),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade200)),
                          child: ListTile(
                            title: Text(s.$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(p == null
                                ? '${TimetableService.labelFor(s.$4)} · Roll ${s.$3} · Not paid'
                                : '${TimetableService.labelFor(s.$4)} · Paid (${p.method}) · Receipt ${p.receiptNo}'),
                            trailing: p == null
                                ? FilledButton(onPressed: () => _record(s), child: const Text('Record payment'))
                                : (p.method == 'online'
                                    ? const Chip(label: Text('Paid online'))
                                    : TextButton(onPressed: () => _undo(s, p), child: const Text('Undo'))),
                          ),
                        );
                      }),
                  ],
                );
              },
            ),
          ),
        ],
      );
}

// ------------------------------------------------------------ BUSES

/// The admin sets up buses: number, route, driver, the attendant who shares location, and the riders.
class _BusesPage extends StatefulWidget {
  const _BusesPage();

  @override
  State<_BusesPage> createState() => _BusesPageState();
}

class _BusesPageState extends State<_BusesPage> {
  String get _schoolId => AuthService.profile!.schoolId!;
  late final _buses = BusService.watchAll(_schoolId);

  Future<void> _edit([Bus? bus]) async {
    final members = AuthService.members(_schoolId);
    final teachers = (await members.where('role', whereIn: [Roles.driver, Roles.teacher]).get()).docs;
    final students = (await members.where('role', isEqualTo: Roles.student).get()).docs
      ..sort((a, b) => '${a.data()['className']}${a.data()['section']}${a.data()['name']}'
          .compareTo('${b.data()['className']}${b.data()['section']}${b.data()['name']}'));
    if (!mounted) return;
    final number = TextEditingController(text: bus?.number ?? '');
    final route = TextEditingController(text: bus?.route ?? '');
    final driver = TextEditingController(text: bus?.driverName ?? '');
    final phone = TextEditingController(text: bus?.driverPhone ?? '');
    var attendant = bus?.attendantUid ?? '';
    if (!teachers.any((t) => t.id == attendant)) attendant = '';
    final riders = {...?bus?.studentUids};
    var filter = '';
    String? error;
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setS) {
          final shown = [
            for (final s in students)
              if (filter.isEmpty || '${s.data()['name']} ${s.data()['className']}'.toLowerCase().contains(filter.toLowerCase())) s
          ];
          return AlertDialog(
            title: Text(bus == null ? 'Add bus' : 'Edit bus ${bus.number}'),
            content: SizedBox(
              width: 460,
              height: 560,
              child: Column(
                children: [
                  TextField(controller: number, decoration: const InputDecoration(labelText: 'Bus number (e.g. Bus 12 / TN 01 AB 1234)')),
                  TextField(controller: route, decoration: const InputDecoration(labelText: 'Route (e.g. Anna Nagar – School)')),
                  Row(children: [
                    Expanded(child: TextField(controller: driver, decoration: const InputDecoration(labelText: 'Driver name'))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: TextField(
                            controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Driver phone'))),
                  ]),
                  DropdownButtonFormField<String>(
                    initialValue: attendant,
                    decoration: const InputDecoration(labelText: 'Shares location (bus driver or teacher login)'),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Nobody yet')),
                      for (final t in teachers) DropdownMenuItem(value: t.id, child: Text('${t.data()['name'] ?? t.id}')),
                    ],
                    onChanged: (v) => setS(() => attendant = v ?? ''),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    Text('Students on this bus: ${riders.length}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const Spacer(),
                    SizedBox(
                      width: 160,
                      child: TextField(
                        decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search, size: 18), hintText: 'Search'),
                        onChanged: (v) => setS(() => filter = v),
                      ),
                    ),
                  ]),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final s in shown)
                          CheckboxListTile(
                            dense: true,
                            value: riders.contains(s.id),
                            title: Text('${s.data()['name'] ?? ''}'),
                            subtitle: Text('Class ${s.data()['className'] ?? ''} ${s.data()['section'] ?? ''}'),
                            onChanged: (v) => setS(() => v == true ? riders.add(s.id) : riders.remove(s.id)),
                          ),
                      ],
                    ),
                  ),
                  if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: saving ? null : () => Navigator.pop(d), child: const Text('Cancel')),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (number.text.trim().isEmpty) {
                          setS(() => error = 'Please enter the bus number.');
                          return;
                        }
                        setS(() => saving = true);
                        try {
                          final t = teachers.where((t) => t.id == attendant);
                          await BusService.save(_schoolId,
                              busId: bus?.id,
                              number: number.text,
                              route: route.text,
                              driverName: driver.text,
                              driverPhone: phone.text,
                              attendantUid: attendant,
                              attendantName: t.isEmpty ? '' : '${t.first.data()['name'] ?? ''}',
                              studentUids: riders.toList(),
                              previousStudentUids: bus?.studentUids ?? const []);
                          if (d.mounted) Navigator.pop(d);
                        } catch (e) {
                          setS(() {
                            saving = false;
                            error = 'Could not save: $e';
                          });
                        }
                      },
                child: Text(saving ? 'Saving…' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _delete(Bus b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete bus?'),
        content: Text('Remove ${b.number}? Its ${b.studentUids.length} students will have no bus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await BusService.delete(_schoolId, b);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not delete: $e')));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: _pad,
        children: [
          const Text('Buses', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.navy)),
          const Text(
              'Pick a teacher/staff login who rides the bus: they press "Start trip" in their app and parents see the bus live.',
              style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(onPressed: () => _edit(), icon: const Icon(Icons.add_rounded), label: const Text('Add bus')),
          ),
          const SizedBox(height: 12),
          StreamBuilder<List<Bus>>(
            stream: _buses,
            builder: (context, snap) {
              if (snap.hasError) return Text('Could not load buses: ${snap.error}', style: const TextStyle(color: Colors.red));
              if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
              if (snap.data!.isEmpty) return const Text('No buses yet.', style: TextStyle(color: AppColors.muted));
              return Column(
                children: [
                  for (final b in snap.data!)
                    Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.grey.shade200)),
                      child: ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.directions_bus_rounded)),
                        title: Text('${b.number}${b.route.isEmpty ? '' : ' · ${b.route}'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text([
                          '${b.studentUids.length} students',
                          if (b.driverName.isNotEmpty) 'Driver ${b.driverName}',
                          b.attendantName.isEmpty ? 'No one shares location yet' : 'Location by ${b.attendantName}',
                        ].join(' · ')),
                        trailing: IconButton(icon: const Icon(Icons.delete_outline_rounded), onPressed: () => _delete(b)),
                        onTap: () => _edit(b),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      );
}


/// Shown on a new school's home page until the basics are set up: logo, classes, teachers, students, parents.
class _SetupChecklist extends StatelessWidget {
  const _SetupChecklist();

  @override
  Widget build(BuildContext context) {
    final schoolId = AuthService.profile?.schoolId;
    if (schoolId == null) return const SizedBox.shrink();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: AuthService.members(schoolId).snapshots(),
      builder: (context, people) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: AuthService.db.collection('schools').doc(schoolId).collection('classes').snapshots(),
        builder: (context, classes) => ValueListenableBuilder<int>(
          valueListenable: SchoolBrand.changed,
          builder: (context, _, _) {
            if (!people.hasData || !classes.hasData) return const SizedBox.shrink();
            int count(String role) => people.data!.docs.where((d) => d.data()['role'] == role).length;
            final steps = <(bool, String, String)>[
              (SchoolBrand.logo != null, 'Add your school logo', 'School profile in the menu'),
              (classes.data!.docs.isNotEmpty, 'Create your classes', 'Classes & teachers'),
              (count(Roles.teacher) > 0, 'Add your teachers', 'People & logins > Teachers App (or import an Excel file)'),
              (count(Roles.student) > 0, 'Add your students', 'People & logins > Students App (or import an Excel file)'),
              (count(Roles.parent) > 0, 'Add parents and link them to their children', 'People & logins > Parents App'),
            ];
            final done = steps.where((x) => x.$1).length;
            if (done == steps.length) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 14),
              child: _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Set up your school · $done of ${steps.length} done',
                        style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy, fontSize: 16)),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: done / steps.length, minHeight: 6, borderRadius: BorderRadius.circular(6)),
                    const SizedBox(height: 8),
                    for (final st in steps)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(st.$1 ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                            color: st.$1 ? AppColors.success : AppColors.muted),
                        title: Text(st.$2,
                            style: TextStyle(fontWeight: FontWeight.w600, decoration: st.$1 ? TextDecoration.lineThrough : null)),
                        subtitle: st.$1 ? null : Text(st.$3),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}


/// Lists what is missing in the school's setup, so nobody is left without a class, a subject, a parent or a child:
/// a teacher with no class, a class with no class teacher or no subject teachers, a student with no class or no
/// parent details, a student whose parent has no login, and a parent with no child.
class _NeedsAttention extends StatelessWidget {
  const _NeedsAttention();

  static List<(String, List<String>)> gaps(List<Map<String, dynamic>> people, List<MapEntry<String, Map<String, dynamic>>> classes) {
    String name(Map<String, dynamic> m) => '${m['name'] ?? '?'}';
    final teachers = people.where((m) => m['role'] == Roles.teacher);
    final students = people.where((m) => m['role'] == Roles.student);
    final parents = people.where((m) => m['role'] == Roles.parent);
    final parentEmails = {for (final p in parents) '${p['email'] ?? ''}'.toLowerCase()};
    String cls(MapEntry<String, Map<String, dynamic>> c) => TimetableService.labelFor(c.key);
    return [
      ('Teachers with no class or subject', [for (final t in teachers) if (((t['classes'] as List?) ?? const []).isEmpty) name(t)]),
      ('Classes with no class teacher', [for (final c in classes) if ('${c.value['classTeacherUid'] ?? ''}'.isEmpty) cls(c)]),
      ('Classes with no subject teachers', [for (final c in classes) if (((c.value['subjects'] as List?) ?? const []).isEmpty) cls(c)]),
      (
        'Students missing class, section or parent details',
        [
          for (final s in students)
            if ('${s['className'] ?? ''}'.trim().isEmpty ||
                '${s['section'] ?? ''}'.trim().isEmpty ||
                '${s['parentName'] ?? ''}'.trim().isEmpty ||
                '${s['parentEmail'] ?? ''}'.trim().isEmpty)
              name(s),
        ]
      ),
      (
        "Students whose parent has no login yet (add the parent in the Parents App folder)",
        [
          for (final s in students)
            if ('${s['parentEmail'] ?? ''}'.trim().isNotEmpty && !parentEmails.contains('${s['parentEmail']}'.trim().toLowerCase()))
              '${name(s)} (${s['parentEmail']})',
        ]
      ),
      ('Parents with no child linked', [for (final p in parents) if (((p['childUids'] as List?) ?? const []).isEmpty) name(p)]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final schoolId = AuthService.profile?.schoolId;
    if (schoolId == null) return const SizedBox.shrink();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: AuthService.members(schoolId).snapshots(),
      builder: (context, people) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: AuthService.db.collection('schools').doc(schoolId).collection('classes').snapshots(),
        builder: (context, classes) {
          if (!people.hasData || !classes.hasData) return const SizedBox.shrink();
          final found = gaps(
            [for (final d in people.data!.docs) d.data()],
            [for (final d in classes.data!.docs) MapEntry(d.id, d.data())],
          ).where((g) => g.$2.isNotEmpty).toList();
          if (found.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(children: [
                    Icon(Icons.warning_amber_rounded, color: AppColors.warning),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text('Needs attention', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy, fontSize: 16)),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  const Text('Fix these so everyone sees their class, subjects and children in their app.',
                      style: TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 8),
                  for (final g in found)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${g.$1} (${g.$2.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(g.$2.take(12).join(', ') + (g.$2.length > 12 ? ' and ${g.$2.length - 12} more' : ''),
                            style: const TextStyle(color: AppColors.muted)),
                      ]),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
