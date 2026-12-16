import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme.dart';
import '../services/audit_log.dart';
import '../services/timetable_service.dart';
import 'owner_tools.dart';
import 'school_profile.dart';

const _roleApps = <(String role, String title, IconData icon)>[
  (Roles.parent, 'Parents App', Icons.family_restroom),
  (Roles.schoolAdmin, 'Admin App', Icons.admin_panel_settings),
  (Roles.teacher, 'Teachers App', Icons.co_present),
  (Roles.student, 'Students App', Icons.school),
];

/// Inside one school: the four role apps with live user counts.
class SchoolDetailScreen extends StatelessWidget {
  const SchoolDetailScreen({super.key, required this.schoolId, required this.school});
  final String schoolId;
  final Map<String, dynamic> school;

  @override
  Widget build(BuildContext context) {
    final name = (school['name'] ?? '') as String;
    return Scaffold(
      appBar: AppBar(
        title: Text(name),
        actions: [
          IconButton(
            tooltip: 'School name and logo',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showSchoolProfileDialog(context, schoolId),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: AuthService.members(schoolId).snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(AuthService.friendly(snap.error!))));
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final members = snap.data!.docs.map((d) => d.data()).toList();
          int count(String role) => members.where((m) => m['role'] == role).length;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('${school['city'] ?? ''} · ${school['plan'] ?? ''} plan · Code ${school['code'] ?? '-'}',
                  style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 4),
              Text('${members.length} total users', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => SchoolDataScreen(schoolId: schoolId, schoolName: name)),
                  ),
                  leading: const CircleAvatar(backgroundColor: AppColors.tealSoft, child: Icon(Icons.storage_outlined, color: AppColors.teal)),
                  title: const Text('All school data', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Fees, attendance, marks, homework, messages and more'),
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
              const SizedBox(height: 10),
              for (final r in _roleApps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RoleAppScreen(schoolId: schoolId, schoolName: name, role: r.$1, title: r.$2),
                        ),
                      ),
                      leading: CircleAvatar(backgroundColor: AppColors.tealSoft, child: Icon(r.$3, color: AppColors.teal)),
                      title: Text(r.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${count(r.$1)} user(s)'),
                      trailing: const Icon(Icons.chevron_right),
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

/// One role app of one school: user counts and the full list of users.
class RoleAppScreen extends StatelessWidget {
  const RoleAppScreen({
    super.key,
    required this.schoolId,
    required this.schoolName,
    required this.role,
    required this.title,
  });
  final String schoolId;
  final String schoolName;
  final String role;
  final String title;

  Future<void> _edit(BuildContext context, Map<String, dynamic> u) async {
    final name = TextEditingController(text: '${u['name'] ?? ''}');
    final cls = TextEditingController(text: '${u['className'] ?? ''}');
    final sec = TextEditingController(text: '${u['section'] ?? ''}');
    final isStudent = role == Roles.student;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit ${u['name'] ?? ''}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
            if (isStudent) TextField(controller: cls, decoration: const InputDecoration(labelText: 'Class')),
            if (isStudent) TextField(controller: sec, decoration: const InputDecoration(labelText: 'Section')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    final changes = <String, dynamic>{
      'name': name.text.trim(),
      if (isStudent) 'className': cls.text.trim(),
      if (isStudent) 'section': sec.text.trim().toUpperCase(),
      if (isStudent && cls.text.trim().isNotEmpty && sec.text.trim().isNotEmpty)
        'classId': TimetableService.classIdFor(cls.text.trim(), sec.text.trim()),
    };
    try {
      final id = u['_id'] as String;
      await AuthService.members(schoolId).doc(id).update(changes);
      if (u['hasLogin'] != false) await AuthService.db.collection('users').doc(id).update(changes);
      await AuditLog.record('Edited ${u['name'] ?? id} (${Roles.label(role)})', schoolId: schoolId, target: id);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AuthService.friendly(e))));
      }
    }
  }

  Future<void> _delete(BuildContext context, Map<String, dynamic> u) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${u['name'] ?? ''}?'),
        content: const Text('They will lose access to this school. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final id = u['_id'] as String;
      final batch = AuthService.db.batch();
      batch.delete(AuthService.members(schoolId).doc(id));
      if (u['hasLogin'] != false) batch.delete(AuthService.db.collection('users').doc(id));
      await batch.commit();
      await AuditLog.record('Deleted ${u['name'] ?? id} (${Roles.label(role)})', schoolId: schoolId, target: id);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AuthService.friendly(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('$schoolName · $title')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: AuthService.members(schoolId).where('role', isEqualTo: role).snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(AuthService.friendly(snap.error!))));
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final users = snap.data!.docs.map((d) => {...d.data(), '_id': d.id}).toList()
            ..sort((a, b) => '${a['name']}'.toLowerCase().compareTo('${b['name']}'.toLowerCase()));
          final withLogin = users.where((u) => u['hasLogin'] != false).length;
          final classes = <String, int>{};
          if (role == Roles.student) {
            for (final u in users) {
              final c = 'Class ${u['className'] ?? '-'} ${u['section'] ?? ''}'.trim();
              classes[c] = (classes[c] ?? 0) + 1;
            }
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  _Stat('Total users', '${users.length}'),
                  const SizedBox(width: 10),
                  _Stat('With login', '$withLogin'),
                  const SizedBox(width: 10),
                  _Stat('No login', '${users.length - withLogin}'),
                ],
              ),
              if (classes.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text('By class', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final e in classes.entries) Chip(label: Text('${e.key}: ${e.value}'))],
                ),
              ],
              const SizedBox(height: 16),
              const Text('Users', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              if (users.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No users added yet.')),
              for (final u in users)
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.tealSoft,
                      child: Text(
                        '${u['name'] ?? ''}'.isEmpty ? '?' : '${u['name']}'.substring(0, 1).toUpperCase(),
                        style: const TextStyle(color: AppColors.teal, fontWeight: FontWeight.w700),
                      ),
                    ),
                    title: Text('${u['name'] ?? ''}'),
                    subtitle: Text([
                      if ('${u['email'] ?? ''}'.isNotEmpty) '${u['email']}',
                      if (role == Roles.student && '${u['className'] ?? ''}'.isNotEmpty)
                        'Class ${u['className']} ${u['section'] ?? ''}',
                      if (u['hasLogin'] == false) 'No login',
                    ].join(' · ')),
                    trailing: PopupMenuButton<String>(
                      tooltip: 'Controls',
                      onSelected: (v) => switch (v) {
                        'edit' => _edit(context, u),
                        'open' => openAsUser(context, schoolId, u),
                        _ => _delete(context, u),
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'open', child: Text('Open their app')),
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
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
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            children: [
              Text(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.teal)),
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(color: Colors.black54)),
            ],
          ),
        ),
      ),
    );
  }
}
