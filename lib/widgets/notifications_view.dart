import 'dart:async';

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/notification_service.dart';
import '../theme.dart';

/// Listens to the signed-in person's alerts once per app screen, and feeds the bell badge, the alert list
/// and the "new alert" pop-up.
class NotificationHub {
  NotificationHub({required this.schoolId, Future<List<String>>? classIds}) {
    _start(classIds);
  }

  final String schoolId;
  final alerts = ValueNotifier<List<AppNotification>>(const []);
  final seen = ValueNotifier<DateTime?>(null);
  final error = ValueNotifier<Object?>(null);

  /// Called for each alert that arrives while the app is open.
  void Function(AppNotification n)? onNew;

  final _subs = <StreamSubscription<Object?>>[];
  final _opened = DateTime.now();
  final _shown = <String>{};
  bool _disposed = false;

  Future<void> _start(Future<List<String>>? classIds) async {
    List<String> ids = const [];
    try {
      ids = await (classIds ?? Future.value(const <String>[]));
    } catch (_) {}
    if (_disposed) return;
    _subs.add(NotificationService.watch(schoolId, classIds: ids).listen(
      (list) {
        error.value = null;
        for (final n in list) {
          final t = n.createdAt;
          if (t != null && t.isAfter(_opened) && _shown.add(n.id)) onNew?.call(n);
        }
        alerts.value = list;
      },
      onError: (Object e) => error.value = e,
    ));
    _subs.add(NotificationService.watchSeen(schoolId).listen((t) => seen.value = t, onError: (_) {}));
  }

  int get unread {
    final s = seen.value;
    return alerts.value.where((n) => s == null || (n.createdAt != null && n.createdAt!.isAfter(s))).length;
  }

  bool isUnread(AppNotification n) {
    final s = seen.value;
    return s == null || (n.createdAt != null && n.createdAt!.isAfter(s));
  }

  Future<void> markSeen() => NotificationService.markSeen(schoolId).catchError((_) {});

  void dispose() {
    _disposed = true;
    for (final s in _subs) {
      s.cancel();
    }
  }
}

/// The bell with the number of unread alerts.
class AlertBell extends StatelessWidget {
  const AlertBell({super.key, required this.hub, required this.onTap});
  final NotificationHub? hub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final h = hub;
    const icon = Icon(Icons.notifications_none_rounded, color: AppColors.navy);
    if (h == null) return IconButton(onPressed: onTap, icon: icon);
    return ListenableBuilder(
      listenable: Listenable.merge([h.alerts, h.seen]),
      builder: (context, _) {
        final n = h.unread;
        return IconButton(
          tooltip: 'Alerts',
          onPressed: onTap,
          icon: Badge(label: Text(n > 99 ? '99+' : '$n'), isLabelVisible: n > 0, child: icon),
        );
      },
    );
  }
}

IconData _iconFor(String type) => switch (type) {
      'homework' => Icons.menu_book_rounded,
      'test' => Icons.quiz_outlined,
      'marks' => Icons.workspace_premium_rounded,
      'attendance' => Icons.how_to_reg_rounded,
      'leave' => Icons.beach_access_outlined,
      'meeting' => Icons.event_available_outlined,
      'review' => Icons.rate_review_outlined,
      'message' => Icons.chat_bubble_outline_rounded,
      _ => Icons.notifications_rounded,
    };

String _when(DateTime? t) {
  if (t == null) return 'just now';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes} min ago';
  if (d.inDays < 1) return '${d.inHours} h ago';
  if (d.inDays < 7) return '${d.inDays} d ago';
  return '${t.day}/${t.month}/${t.year}';
}

/// The list of alerts. Opening it marks them read; tapping one opens its page via [onOpen].
class AlertList extends StatefulWidget {
  const AlertList({super.key, required this.hub, required this.onOpen});
  final NotificationHub? hub;

  /// Opens the page an alert is about, by its section label (e.g. "Homework").
  final void Function(String section) onOpen;

  @override
  State<AlertList> createState() => _AlertListState();
}

class _AlertListState extends State<AlertList> {
  DateTime? _seenBefore; // unread marks stay visible while the list is open

  @override
  void initState() {
    super.initState();
    _seenBefore = widget.hub?.seen.value;
    widget.hub?.markSeen();
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.hub;
    if (h == null) return const Text('Alerts are not available.');
    return ListenableBuilder(
      listenable: Listenable.merge([h.alerts, h.error]),
      builder: (context, _) {
        if (h.error.value != null) {
          return Card(child: Padding(padding: const EdgeInsets.all(16), child: Text('Could not load alerts: ${AuthService.friendly(h.error.value!)}')));
        }
        final list = h.alerts.value;
        if (list.isEmpty) {
          return const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No alerts yet. You will see school updates here.')));
        }
        return Column(
          children: [
            for (final n in list)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFFFE4E6),
                    child: Icon(_iconFor(n.type), color: const Color(0xFFE11D48), size: 18),
                  ),
                  title: Text(
                    n.title,
                    style: TextStyle(
                      color: AppColors.navy,
                      fontWeight: (_seenBefore == null || (n.createdAt?.isAfter(_seenBefore!) ?? true)) ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                  subtitle: Text([if (n.body.isNotEmpty) n.body, _when(n.createdAt)].join('\n'), maxLines: 3, overflow: TextOverflow.ellipsis),
                  isThreeLine: n.body.isNotEmpty,
                  trailing: n.section.isEmpty ? null : const Icon(Icons.chevron_right),
                  onTap: n.section.isEmpty ? null : () => widget.onOpen(n.section),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Shows a pop-up for a new alert, with a button to open its page.
void showNewAlert(BuildContext context, AppNotification n, void Function(String section) onOpen) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger?.showSnackBar(SnackBar(
    content: Text(n.body.isEmpty ? n.title : '${n.title}\n${n.body}', maxLines: 3, overflow: TextOverflow.ellipsis),
    duration: const Duration(seconds: 6),
    action: n.section.isEmpty ? null : SnackBarAction(label: 'Open', onPressed: () => onOpen(n.section)),
  ));
}
