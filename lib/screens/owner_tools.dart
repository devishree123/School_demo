import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/audit_log.dart';
import '../services/auth_service.dart';
import '../services/school_brand.dart';
import '../theme.dart';
import 'admin_home.dart';
import 'driver_home.dart';
import 'parent_home.dart';
import 'student_home.dart';
import 'teacher_home.dart';

/// Opens the real app of one person (admin, teacher, parent, student or driver) exactly as they see it,
/// with a bar on top to go back. Used by the owner to reproduce a bug. Your own owner sign-in is kept.
Future<void> openAsUser(
  BuildContext context,
  String schoolId,
  Map<String, dynamic> u,
) async {
  final role = '${u['role'] ?? ''}';
  final home = switch (role) {
    Roles.schoolAdmin => const AdminHome(),
    Roles.teacher => const TeacherHome(),
    Roles.student => const StudentHome(),
    Roles.parent => const ParentHome(),
    Roles.driver => const DriverHome(),
    _ => null,
  };
  if (home == null) return;
  final id = '${u['_id'] ?? u['uid'] ?? ''}';
  if (id.isEmpty) return;
  final saved = AuthService.profile;
  final navigator = Navigator.of(context);
  final school = await AuthService.db.collection('schools').doc(schoolId).get();
  // Prefer the full login record (it carries class links); fall back to the school member record.
  var data = u;
  try {
    final login = await AuthService.db.collection('users').doc(id).get();
    if (login.exists && login.data() != null) data = {...u, ...login.data()!};
  } catch (_) {}
  AuthService.profile = Profile.fromMap(id, {
    ...data,
    'role': role,
    'schoolId': schoolId,
  });
  SchoolBrand.load(school.data());
  await AuditLog.record(
    'Opened the app as ${data['name'] ?? id} ($role)',
    schoolId: schoolId,
    target: id,
  );
  try {
    await navigator.push(
      MaterialPageRoute(
        builder: (ctx) => Material(
          child: Column(
            children: [
              Material(
                color: AppColors.gold,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.visibility, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Owner view: ${data['name'] ?? ''} · ${Roles.label(role)}. Anything you change here is saved for real.',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Back to owner'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(child: home),
            ],
          ),
        ),
      ),
    );
  } finally {
    AuthService.profile = saved;
    SchoolBrand.reset();
  }
}

/// Every kind of record a school keeps, with how many there are. Tap one to read it.
class SchoolDataScreen extends StatelessWidget {
  const SchoolDataScreen({
    super.key,
    required this.schoolId,
    required this.schoolName,
  });
  final String schoolId;
  final String schoolName;

  static const collections = <(String id, String title, IconData icon)>[
    ('classes', 'Classes', Icons.class_outlined),
    ('timetables', 'Timetables', Icons.calendar_view_week),
    ('attendance', 'Teacher-marked attendance', Icons.fact_check_outlined),
    ('studentAttendance', 'Student attendance', Icons.how_to_reg_outlined),
    ('homework', 'Homework', Icons.menu_book_outlined),
    ('assessments', 'Tests', Icons.quiz_outlined),
    ('marks', 'Marks', Icons.grade_outlined),
    ('fees', 'Fees', Icons.currency_rupee),
    ('feePayments', 'Fee payments', Icons.payments_outlined),
    ('events', 'Events', Icons.event_outlined),
    ('meetings', 'Parent meetings', Icons.groups_outlined),
    ('leaveRequests', 'Student leave', Icons.beach_access_outlined),
    ('studentReviews', 'Student reviews', Icons.rate_review_outlined),
    ('teacherReviews', 'Teacher reviews', Icons.reviews_outlined),
    ('staff', 'Staff', Icons.badge_outlined),
    ('staffAttendance', 'Staff attendance', Icons.event_available_outlined),
    ('staffLeave', 'Staff leave', Icons.time_to_leave_outlined),
    ('salaries', 'Salaries', Icons.account_balance_wallet_outlined),
    ('salaryPayments', 'Salary payments', Icons.receipt_long_outlined),
    ('buses', 'Buses', Icons.directions_bus_outlined),
    ('quizzes', 'Quizzes', Icons.psychology_outlined),
    ('focusSessions', 'Focus sessions', Icons.timer_outlined),
    ('notifications', 'Alerts sent', Icons.notifications_outlined),
    ('threads', 'Message conversations', Icons.forum_outlined),
    ('activity', 'Activity', Icons.timeline),
  ];

  Future<int> _count(String c) async {
    final r = await AuthService.db
        .collection('schools')
        .doc(schoolId)
        .collection(c)
        .count()
        .get();
    return r.count ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('$schoolName · all data')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final c in collections)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.tealSoft,
                  child: Icon(c.$3, color: AppColors.teal),
                ),
                title: Text(
                  c.$2,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                trailing: FutureBuilder<int>(
                  future: _count(c.$1),
                  builder: (_, s) => Text(
                    s.hasError
                        ? 'no access'
                        : s.hasData
                        ? '${s.data}'
                        : '…',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CollectionViewerScreen(
                      schoolId: schoolId,
                      collection: c.$1,
                      title: c.$2,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _show(dynamic v) {
  if (v is Timestamp) return v.toDate().toLocal().toString().split('.').first;
  if (v is Map)
    return '{${v.entries.map((e) => '${e.key}: ${_show(e.value)}').join(', ')}}';
  if (v is List) return '[${v.map(_show).join(', ')}]';
  return '$v';
}

/// The newest 200 records of one kind, readable, with delete.
class CollectionViewerScreen extends StatelessWidget {
  const CollectionViewerScreen({
    super.key,
    required this.schoolId,
    required this.collection,
    required this.title,
  });
  final String schoolId;
  final String collection;
  final String title;

  Future<void> _open(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> d,
  ) async {
    final data = d.data();
    final del = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(d.id, style: const TextStyle(fontSize: 14)),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: SelectableText(
              [for (final e in data.entries) '${e.key}: ${_show(e.value)}']
                  .join('\n\n'),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Delete this record',
              style: TextStyle(color: Colors.red),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Close'),
          ),
        ],
      ),
    );
    if (del != true || !context.mounted) return;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this record?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    try {
      await d.reference.delete();
      await AuditLog.record(
        'Deleted a record from $title',
        schoolId: schoolId,
        target: '$collection/${d.id}',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(AuthService.friendly(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: AuthService.db
            .collection('schools')
            .doc(schoolId)
            .collection(collection)
            .limit(200)
            .snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(AuthService.friendly(snap.error!)),
              ),
            );
          }
          if (!snap.hasData)
            return const Center(child: CircularProgressIndicator());
          final docs = snap.data!.docs;
          if (docs.isEmpty)
            return const Center(child: Text('Nothing here yet.'));
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Showing ${docs.length} record(s), up to 200.',
                style: const TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 8),
              for (final d in docs)
                Card(
                  child: ListTile(
                    onTap: () => _open(context, d),
                    title: Text(
                      d.id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      d
                          .data()
                          .entries
                          .take(4)
                          .map((e) => '${e.key}: ${_show(e.value)}')
                          .join(' · '),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// What the owner changed, newest first.
class AuditLogScreen extends StatelessWidget {
  const AuditLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Owner audit log')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: AuthService.db
            .collection('auditLog')
            .orderBy('at', descending: true)
            .limit(200)
            .snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(AuthService.friendly(snap.error!)),
              ),
            );
          }
          if (!snap.hasData)
            return const Center(child: CircularProgressIndicator());
          final docs = snap.data!.docs;
          if (docs.isEmpty)
            return const Center(child: Text('No changes recorded yet.'));
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final d in docs)
                Card(
                  child: ListTile(
                    title: Text('${d['action']}'),
                    subtitle: Text(
                      [
                        if (d.data()['at'] is Timestamp) _show(d['at']),
                        if (d.data()['schoolId'] != null)
                          'school ${d['schoolId']}',
                        if (d.data()['target'] != null) '${d['target']}',
                      ].join(' · '),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
