import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme.dart';
import 'activity_screen.dart';
import 'cambridge_screen.dart';
import 'error_logs_screen.dart';
import '../services/audit_log.dart';
import '../services/school_directory.dart';
import 'owner_tools.dart';
import 'school_detail.dart';
import 'school_profile.dart';
import '../widgets/school_brand_widgets.dart';
import 'enquiries_screen.dart';

/// Owner-only screen. Access is controlled by the real sign-in (role "superadmin"),
/// and by the database rules, so nobody else can read or change schools.
class SuperAdminScreen extends StatefulWidget {
  const SuperAdminScreen({super.key});

  @override
  State<SuperAdminScreen> createState() => _SuperAdminScreenState();
}

class _SuperAdminScreenState extends State<SuperAdminScreen> {
  CollectionReference<Map<String, dynamic>> get _schools =>
      AuthService.db.collection('schools');

  /// A short school code such as GRE482, made from the school name.
  String _codeFor(String name) {
    final letters = name.toUpperCase().replaceAll(RegExp('[^A-Z]'), '');
    final head = letters.length >= 3
        ? letters.substring(0, 3)
        : letters.padRight(3, 'X');
    return '$head${100 + Random().nextInt(900)}';
  }

  Future<void> _addSchool() async {
    final name = TextEditingController();
    final city = TextEditingController();
    final students = TextEditingController();
    final adminName = TextEditingController();
    final adminEmail = TextEditingController();
    final adminPassword = TextEditingController();
    final phone = TextEditingController();
    final address = TextEditingController();
    final contactEmail = TextEditingController();
    String logo = '';
    String plan = 'Growth';
    String? error;
    bool busy = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          Future<void> save() async {
            if (name.text.trim().isEmpty ||
                adminName.text.trim().isEmpty ||
                adminEmail.text.trim().isEmpty ||
                adminPassword.text.length < 6) {
              setD(
                () => error = 'Fill the school name, admin name, admin email and a password of 6 or more characters.',
              );
              return;
            }
            setD(() {
              busy = true;
              error = null;
            });
            try {
              // 1) the school admin's login, 2) the school record, 3) the admin's profile
              final uid = await AuthService.createLogin(
                adminEmail.text,
                adminPassword.text,
              );
              final ref = _schools.doc();
              final batch = AuthService.db.batch();
              batch.set(ref, {
                'name': name.text.trim(),
                'city': city.text.trim(),
                'plan': plan,
                'studentLimit': int.tryParse(students.text.trim()) ?? 0,
                'phone': phone.text.trim(),
                'address': address.text.trim(),
                'contactEmail': contactEmail.text.trim(),
                if (logo.isNotEmpty) 'logo': logo,
                'code': _codeFor(name.text),
                'adminEmail': adminEmail.text.trim(),
                'active': true,
                'createdAt': FieldValue.serverTimestamp(),
              });
              final adminData = {
                'role': Roles.schoolAdmin,
                'schoolId': ref.id,
                'name': adminName.text.trim(),
                'email': adminEmail.text.trim(),
              };
              batch.set(AuthService.db.collection('users').doc(uid), adminData);
              batch.set(ref.collection('members').doc(uid), {
                ...adminData,
                'createdAt': FieldValue.serverTimestamp(),
              });
              batch.set(
                AuthService.db.collection('schoolDirectory').doc(ref.id),
                {
                  'name': name.text.trim(),
                  'city': city.text.trim(),
                  'active': true,
                },
              );
              await batch.commit();
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'School added. Give ${adminEmail.text.trim()} their temporary password so they can sign in as School admin.',
                    ),
                    duration: const Duration(seconds: 8),
                  ),
                );
              }
            } catch (e) {
              setD(() {
                busy = false;
                error = AuthService.friendly(e);
              });
            }
          }

          return AlertDialog(
            title: const Text('Add a school'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(
                        labelText: 'School name',
                      ),
                    ),
                    TextField(
                      controller: city,
                      decoration: const InputDecoration(labelText: 'City'),
                    ),
                    TextField(
                      controller: address,
                      decoration: const InputDecoration(labelText: 'Address'),
                    ),
                    TextField(
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Office phone',
                      ),
                    ),
                    TextField(
                      controller: contactEmail,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Office email',
                      ),
                    ),
                    const SizedBox(height: 10),
                    LogoField(
                      value: logo,
                      onChanged: (v) => setD(() => logo = v),
                    ),
                    TextField(
                      controller: students,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Number of students allowed',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: plan,
                      decoration: const InputDecoration(labelText: 'Plan'),
                      items: const ['Essential', 'Growth', 'Premium']
                          .map(
                            (p) => DropdownMenuItem(value: p, child: Text(p)),
                          )
                          .toList(),
                      onChanged: (v) => setD(() => plan = v ?? plan),
                    ),
                    const Divider(height: 28),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'School admin login',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextField(
                      controller: adminName,
                      decoration: const InputDecoration(
                        labelText: 'Admin name',
                      ),
                    ),
                    TextField(
                      controller: adminEmail,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Admin email',
                      ),
                    ),
                    TextField(
                      controller: adminPassword,
                      decoration: const InputDecoration(
                        labelText: 'Temporary password (6 or more characters)',
                      ),
                    ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          error!,
                          style: const TextStyle(color: AppColors.danger),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: busy ? null : save,
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    // Keeps the public school list (the picker on the landing page) in step with the schools.
    SchoolDirectory.backfill().catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Super admin: schools'),
        actions: [
          IconButton(
            tooltip: 'Admission enquiries',
            icon: const Icon(Icons.how_to_reg_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const AdmissionEnquiriesScreen(),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Cambridge registrations',
            icon: const Icon(Icons.translate),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const CambridgeInterestsScreen(),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Owner audit log',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AuditLogScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Activity: all schools',
            icon: const Icon(Icons.timeline),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ActivityScreen()),
            ),
          ),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: AuthService.db.collection('errorLogs').snapshots(),
            builder: (context, snap) {
              final n = snap.data?.docs.length ?? 0;
              return IconButton(
                tooltip: 'App errors',
                icon: Badge(
                  isLabelVisible: n > 0,
                  label: Text('$n'),
                  child: const Icon(Icons.bug_report),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ErrorLogsScreen()),
                ),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addSchool,
        icon: const Icon(Icons.add),
        label: const Text('Add school'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _schools.orderBy('createdAt', descending: true).snapshots(),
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
          final active = docs.where((d) => d.data()['active'] != false).length;

          return Column(
            children: [
              Container(
                width: double.infinity,
                color: AppColors.navy,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                child: Text(
                  '${docs.length} school(s) added · $active active',
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
              Expanded(
                child: docs.isEmpty
                    ? const Center(
                        child: Text('No schools yet. Tap Add school.'),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                        itemCount: docs.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final d = docs[i];
                          final s = d.data();
                          final name = (s['name'] ?? '') as String;
                          return Card(
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => SchoolDetailScreen(
                                    schoolId: d.id,
                                    school: s,
                                  ),
                                ),
                              ),
                              isThreeLine: true,
                              leading: SchoolAvatar(school: s),
                              title: Text(
                                name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${s['city'] ?? ''} · ${s['plan'] ?? ''} plan · up to ${s['studentLimit'] ?? 0} students\n'
                                'Code ${s['code'] ?? '-'} · Admin ${s['adminEmail'] ?? '-'}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Switch(
                                    value: s['active'] != false,
                                    onChanged: (v) {
                                      d.reference.update({'active': v});
                                      AuthService.db
                                          .collection('schoolDirectory')
                                          .doc(d.id)
                                          .set({
                                            'name': name,
                                            'city': '${s['city'] ?? ''}',
                                            'active': v,
                                          });
                                      AuditLog.record(
                                        v
                                            ? 'Switched school on'
                                            : 'Switched school off',
                                        schoolId: d.id,
                                        target: name,
                                      );
                                    },
                                  ),
                                  const Icon(Icons.chevron_right),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
