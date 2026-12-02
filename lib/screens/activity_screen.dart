import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/activity_log.dart';
import '../services/auth_service.dart';
import '../theme.dart';

/// Live feed of what teachers, students and parents are doing.
/// [schoolId] set: one school (school admin). Null: every school (super admin).
class ActivityFeed extends StatefulWidget {
  const ActivityFeed({super.key, this.schoolId});
  final String? schoolId;

  @override
  State<ActivityFeed> createState() => _ActivityFeedState();
}

class _ActivityFeedState extends State<ActivityFeed> {
  String _role = 'all';
  Map<String, String> _schoolNames = {};

  @override
  void initState() {
    super.initState();
    if (widget.schoolId == null) _loadSchoolNames();
  }

  Future<void> _loadSchoolNames() async {
    try {
      final s = await AuthService.db.collection('schools').get();
      if (mounted) setState(() => _schoolNames = {for (final d in s.docs) d.id: (d.data()['name'] ?? d.id) as String});
    } catch (_) {}
  }

  IconData _icon(String role) => switch (role) {
        Roles.teacher => Icons.co_present,
        Roles.student => Icons.school,
        Roles.parent => Icons.family_restroom,
        _ => Icons.person,
      };

  String _when(String iso) {
    final t = DateTime.tryParse(iso)?.toLocal();
    if (t == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)} ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final query = widget.schoolId == null
        ? AuthService.db.collectionGroup('activity')
        : ActivityLog.forSchool(widget.schoolId!);

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: query.snapshots(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(AuthService.friendly(snap.error!))));
        }
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final all = snap.data!.docs.map((d) => d.data()).toList()
          ..sort((a, b) => ((b['at'] ?? '') as String).compareTo((a['at'] ?? '') as String));
        final rows = (_role == 'all' ? all : all.where((e) => e['role'] == _role).toList()).take(300).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            const Text('Activity', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.navy)),
            Text(
              widget.schoolId == null
                  ? 'What teachers, students and parents are doing, across all schools'
                  : 'What your teachers, students and parents are doing',
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final r in const ['all', Roles.teacher, Roles.student, Roles.parent])
                  ChoiceChip(
                    label: Text(r == 'all' ? 'Everyone' : '${Roles.label(r)}s'),
                    selected: _role == r,
                    onSelected: (_) => setState(() => _role = r),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (rows.isEmpty)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No activity yet.', style: TextStyle(color: AppColors.muted)))),
            for (final e in rows)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(child: Icon(_icon((e['role'] ?? '') as String), size: 20)),
                  title: Text('${e['name'] ?? e['email'] ?? 'Unknown'} · ${e['action'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                  subtitle: Text([
                    Roles.label((e['role'] ?? '') as String),
                    if (widget.schoolId == null) _schoolNames[e['schoolId']] ?? (e['schoolId'] ?? '') as String,
                    if (e['detail'] != null && (e['detail'] as String).isNotEmpty) e['detail'] as String,
                  ].join(' · ')),
                  trailing: Text(_when((e['at'] ?? '') as String), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Full-screen wrapper used by the super admin.
class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(title: const Text('Activity: all schools')), body: const ActivityFeed());
}
