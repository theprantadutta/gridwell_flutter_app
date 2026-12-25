import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/notifications/notification_service.dart';
import '../services/notifications/push_service.dart';
import 'online.dart';
import 'settings.dart';

/// Overridden in main() with the initialized service.
final notificationServiceProvider = Provider<NotificationService>((ref) => NotificationService());

/// The 7pm daily reminder: a handful of local notifications, rescheduled on
/// every app start and resume and after a daily is solved. Skips today when
/// today's daily is already solved.
class ReminderScheduler {
  ReminderScheduler(this._ref);

  final Ref _ref;
  static const hour = 19;

  /// Which days from now get a note. It thins out, then stops: someone who has
  /// not opened the app for a week is left alone.
  static const daysAhead = [0, 1, 2, 4, 6];

  Future<void> _running = Future.value();

  /// Calls queue up: start, resume and a solved daily can land together, and
  /// two passes interleaving would leave a cancelled day scheduled.
  Future<void> reschedule() => _running = _running.then((_) => _reschedule()).catchError((_) {});

  Future<void> _reschedule() async {
    final service = _ref.read(notificationServiceProvider);
    final settings = _ref.read(settingsProvider);
    await service.cancelReminders();
    if (!settings.dailyReminder || !settings.notificationsAsked || !await service.permitted) return;
    final now = DateTime.now();
    final results = _ref.read(dailyResultsProvider).value ?? const {};
    final todaySolved = results[localDateString(now)]?.solved ?? false;
    final skipToday = todaySolved || now.hour >= hour;
    // A few days ahead, so a player who stays away is still told; opening the
    // app starts the count again.
    for (final (slot, ahead) in daysAhead.indexed) {
      final day = DateTime(now.year, now.month, now.day + ahead + (skipToday ? 1 : 0));
      final puzzle = dailyFor(_ref, localDateString(day));
      if (puzzle == null) continue;
      await service.scheduleReminder(
        slot,
        DateTime(day.year, day.month, day.day, hour),
        title: "Today's puzzle is ready",
        body: '${puzzle.width}×${puzzle.height}, no guessing. Can you tell what it is?',
      );
    }
  }

  /// After a solve, if the player says yes: ask the OS, remember the
  /// answer, schedule.
  Future<bool> optIn() async {
    final granted = await _ref.read(notificationServiceProvider).requestPermission();
    await _ref.read(settingsProvider.notifier).update((s) => s.copyWith(notificationsAsked: true, dailyReminder: granted));
    unawaited(reschedule());
    if (granted) unawaited(_ref.read(pushRegistrarProvider).register());
    return granted;
  }

  Future<void> decline() =>
      _ref.read(settingsProvider.notifier).update((s) => s.copyWith(notificationsAsked: true, dailyReminder: false));
}

final reminderSchedulerProvider = Provider((ref) => ReminderScheduler(ref));

final pushServiceProvider = Provider((ref) => PushService());

/// Keeps the server holding this device's push token, for the signed-in
/// account, once notifications are allowed. Runs on start and resume, after
/// opting in, after any sign-in change, and when Firebase rotates the token.
class PushRegistrar {
  PushRegistrar(this._ref);

  final Ref _ref;
  String? _registered;
  bool _listening = false;

  /// Forget what was registered (the account changed), so the next
  /// [register] sends the token for the new account.
  void reset() => _registered = null;

  Future<void> register({String? token}) async {
    if (!await _ref.read(notificationServiceProvider).permitted) return;
    final push = _ref.read(pushServiceProvider);
    final t = token ?? await push.token();
    if (t == null || t == _registered) return;
    if (!await _ref.read(onlineSessionProvider).ensureSignedIn()) return;
    if (await _ref.read(apiClientProvider).registerToken(t, push.platform, tzOffsetMinutes)) _registered = t;
  }

  /// Token rotation and pushes received while the app is open.
  void listen() {
    if (_listening) return;
    _listening = true;
    final push = _ref.read(pushServiceProvider);
    push.tokenRefreshes.listen((t) => register(token: t));
    push.foregroundMessages.listen(
        (m) => _ref.read(notificationServiceProvider).showNow(title: m.title, body: m.body));
  }
}

final pushRegistrarProvider = Provider((ref) => PushRegistrar(ref));
