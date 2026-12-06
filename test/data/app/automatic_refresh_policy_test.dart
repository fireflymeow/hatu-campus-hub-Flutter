import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/automatic_refresh_policy.dart';
import 'package:hatucampushub/data/app/foreground_refresh_connector.dart';

void main() {
  test('onlyFirstAttemptOrThreeHoursTriggersAutomaticRefresh', () {
    const last = 100;
    const interval = AutomaticRefreshPolicy.intervalMillis;
    expect(AutomaticRefreshPolicy.isDue(last, 0), isTrue);
    expect(AutomaticRefreshPolicy.isDue(last + interval - 1, last), isFalse);
    expect(AutomaticRefreshPolicy.isDue(last + interval, last), isTrue);
  });

  test('clockRollbackDoesNotBlockRefreshIndefinitely', () {
    expect(AutomaticRefreshPolicy.isDue(100, 200), isTrue);
  });

  testWidgets(
    'only foreground and newly validated connections trigger checks',
    (tester) async {
      final foreground = StreamController<bool>.broadcast();
      final network = StreamController<bool>.broadcast();
      var checks = 0;
      final connector = ForegroundRefreshConnector(
        foreground: foreground.stream,
        validatedNetwork: network.stream,
        refresh: () async => checks++,
      );
      network.add(true);
      await tester.pump();
      expect(checks, 0);
      foreground.add(true);
      await tester.pump();
      expect(checks, 1);
      network.add(true);
      network.add(false);
      network.add(true);
      await tester.pump();
      expect(checks, 2);
      await tester.pump(const Duration(minutes: 1));
      expect(checks, 3);
      foreground.add(false);
      await tester.pump();
      await tester.pump(const Duration(minutes: 2));
      expect(checks, 3);
      unawaited(connector.dispose());
      foreground.add(true);
      await tester.pump(const Duration(minutes: 1));
      expect(checks, 3);
      unawaited(foreground.close());
      unawaited(network.close());
    },
  );
}
