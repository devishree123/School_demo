import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import '../theme.dart';

/// Owner-only: every error any user hit in any app, with the exact message and stack trace.
class ErrorLogsScreen extends StatelessWidget {
  const ErrorLogsScreen({super.key});

  Future<void> _clearAll(BuildContext context, List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear all errors?'),
        content: Text('This deletes ${docs.length} error record(s).'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Clear')),
        ],
      ),
    );
    if (ok != true) return;
    final batch = AuthService.db.batch();
    for (final d in docs) {
      batch.delete(d.reference);
    }
    await batch.commit();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: AuthService.db.collection('errorLogs').orderBy('createdAt', descending: true).limit(200).snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        return Scaffold(
          appBar: AppBar(
            title: const Text('App errors'),
            actions: [
              if (docs.isNotEmpty)
                IconButton(
                  tooltip: 'Clear all',
                  icon: const Icon(Icons.delete_sweep),
                  onPressed: () => _clearAll(context, docs),
                ),
            ],
          ),
          body: Builder(builder: (_) {
            if (snap.hasError) {
              return Center(child: Padding(padding: const EdgeInsets.all(24), child: SelectableText(AuthService.friendly(snap.error!))));
            }
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            if (docs.isEmpty) return const Center(child: Text('No errors recorded. All good.'));
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: docs.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final d = docs[i];
                final e = d.data();
                final who = '${e['userEmail'] ?? 'not signed in'} (${e['role'] ?? '-'})';
                final full = 'Error: ${e['message']}\nWhen: ${e['createdAt']}\nUser: $who\n'
                    'School: ${e['schoolId'] ?? '-'}\nWhere: ${e['where']}\n\n${e['stack'] ?? ''}';
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    shape: const Border(),
                    collapsedShape: const Border(),
                    leading: const Icon(Icons.error_outline, color: AppColors.danger),
                    title: Text('${e['message']}', maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text('$who · ${e['createdAt'] ?? ''}'),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(full, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          TextButton.icon(
                            icon: const Icon(Icons.copy, size: 18),
                            label: const Text('Copy'),
                            onPressed: () => Clipboard.setData(ClipboardData(text: full)),
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.check, size: 18),
                            label: const Text('Mark fixed'),
                            onPressed: () => d.reference.delete(),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          }),
        );
      },
    );
  }
}
