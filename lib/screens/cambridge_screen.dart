import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme.dart';
import '../widgets/tilt_card.dart';

/// The Cambridge programs the school offers (fixed content shown on this page).
const cambridgePrograms = [
  ['IELTS', 'English test for study and work abroad. Listening, reading, writing, speaking.'],
  ['Cambridge English: First (B2)', 'Upper-intermediate English exam recognised by many schools and employers.'],
  ['Cambridge English: Key (A2)', 'Starter English exam for younger students building basic skills.'],
];

/// Open to everyone (no sign-in): Cambridge and IELTS programs with a "Register interest" form.
/// Each registration is saved to Firestore "cambridgeInterest" for the super admin.
class CambridgeScreen extends StatelessWidget {
  const CambridgeScreen({super.key});

  Future<void> _register(BuildContext context, String program) async {
    final name = TextEditingController();
    final email = TextEditingController();
    final phone = TextEditingController();
    String? error;
    bool busy = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('Register interest: $program'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: name, decoration: const InputDecoration(labelText: 'Full name')),
                  TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
                  TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number')),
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
                      if (name.text.trim().isEmpty || (email.text.trim().isEmpty && phone.text.trim().isEmpty)) {
                        setD(() => error = 'Enter your name and an email or phone number.');
                        return;
                      }
                      setD(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await AuthService.db.collection('cambridgeInterest').add({
                          'program': program,
                          'name': name.text.trim(),
                          'email': email.text.trim(),
                          'phone': phone.text.trim(),
                          'createdAt': DateTime.now().toUtc().toIso8601String(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Thank you. We will contact you soon.')));
                        }
                      } catch (e) {
                        setD(() {
                          busy = false;
                          error = AuthService.friendly(e);
                        });
                      }
                    },
              child: const Text('Send'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cambridge and IELTS programs')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Open to everyone. No sign-in needed.', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 4),
          const Text('Register interest. Exam dates and fees come from the exam partner.', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 12),
          ...cambridgePrograms.map((p) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TiltCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p[0], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.navy)),
                      const SizedBox(height: 4),
                      Text(p[1], style: const TextStyle(color: AppColors.muted)),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.tonal(onPressed: () => _register(context, p[0]), child: const Text('Register interest')),
                      ),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }
}

/// Super admin: everyone who registered interest.
class CambridgeInterestsScreen extends StatelessWidget {
  const CambridgeInterestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cambridge registrations')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: AuthService.db.collection('cambridgeInterest').snapshots(),
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(AuthService.friendly(snap.error!)));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final rows = snap.data!.docs.map((d) => d.data()).toList()
            ..sort((a, b) => '${b['createdAt']}'.compareTo('${a['createdAt']}'));
          if (rows.isEmpty) return const Center(child: Text('No registrations yet.'));
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final r in rows)
                Card(
                  child: ListTile(
                    title: Text('${r['name']} · ${r['program']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text([if ('${r['email']}'.isNotEmpty) '${r['email']}', if ('${r['phone']}'.isNotEmpty) '${r['phone']}'].join(' · ')),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
