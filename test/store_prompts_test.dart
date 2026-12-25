import 'package:flutter_test/flutter_test.dart';
import 'package:gridwell_flutter_app/services/store/app_review_service.dart';
import 'package:gridwell_flutter_app/services/store/app_update_service.dart';

void main() {
  group('review gate', () {
    final now = DateTime(2026, 12, 1);
    bool ask({int solved = 4, Duration? sinceAsked}) => shouldAskForReview(
      solved: solved,
      lastAskedAt: sinceAsked == null ? null : now.subtract(sinceAsked),
      now: now,
    );

    test('asks from the fourth solve', () {
      expect(ask(solved: 3), isFalse);
      expect(ask(), isTrue);
    });
    test('leaves 60 days between asks', () {
      expect(ask(sinceAsked: const Duration(days: 59)), isFalse);
      expect(ask(sinceAsked: const Duration(days: 60)), isTrue);
    });
  });

  group('update flow', () {
    UpdateFlow flow({
      bool available = true,
      int priority = 0,
      bool immediate = true,
      bool flexible = true,
      Duration? declined,
    }) => decideUpdateFlow(
      updateAvailable: available,
      priority: priority,
      immediateAllowed: immediate,
      flexibleAllowed: flexible,
      sinceDeclined: declined,
    );

    test(
      'nothing without an update',
      () => expect(flow(available: false), UpdateFlow.none),
    );
    test('flexible by default', () => expect(flow(), UpdateFlow.flexible));
    test(
      'blocking only at high priority',
      () => expect(flow(priority: 4), UpdateFlow.immediate),
    );
    test('a decline is left alone for a day', () {
      expect(flow(declined: const Duration(hours: 23)), UpdateFlow.none);
      expect(flow(declined: const Duration(hours: 24)), UpdateFlow.flexible);
    });
    test('an urgent release ignores a decline', () {
      expect(
        flow(priority: 5, declined: const Duration(hours: 1)),
        UpdateFlow.immediate,
      );
    });
    test(
      'never blocks for a routine release',
      () => expect(flow(flexible: false), UpdateFlow.none),
    );
  });
}
