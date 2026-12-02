import 'package:flutter/foundation.dart';

import 'auth_service.dart';

/// Sends every app error (any role, any school) to Firestore "errorLogs"
/// so the super admin can read the exact message and stack trace.
class ErrorLog {
  static String? _last;
  static DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);

  static void install() {
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      previous?.call(details);
      report(details.exception, details.stack, where: details.library ?? 'flutter');
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      report(error, stack, where: 'platform');
      return true;
    };
  }

  static Future<void> report(Object error, StackTrace? stack, {String where = 'app'}) async {
    try {
      final message = error.toString();
      // Skip the same error repeated within 5 seconds, so a looping error cannot flood the log.
      final now = DateTime.now();
      if (message == _last && now.difference(_lastAt).inSeconds < 5) return;
      _last = message;
      _lastAt = now;

      final p = AuthService.profile;
      await AuthService.db.collection('errorLogs').add({
        'message': message.length > 2000 ? message.substring(0, 2000) : message,
        'stack': (stack?.toString() ?? '').length > 6000 ? stack.toString().substring(0, 6000) : (stack?.toString() ?? ''),
        'where': where,
        'role': p?.role ?? 'signed-out',
        'schoolId': p?.schoolId,
        'userEmail': p?.email ?? AuthService.user?.email,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (_) {
      // Logging must never cause another error.
    }
  }
}
