import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:soft_tennis_scoring/utils/single_flight.dart';

void main() {
  group('SingleFlight', () {
    test('走っている間に来た処理は捨てる（連打で二重に書き込まない）', () async {
      final gate = SingleFlight();
      final release = Completer<void>();
      var calls = 0;

      final first = gate.run(() async {
        calls++;
        await release.future;
      });
      await gate.run(() async => calls++);
      expect(calls, 1);

      release.complete();
      await first;
      expect(calls, 1);
    });

    test('終わったあとは次の処理を受け付ける', () async {
      final gate = SingleFlight();
      var calls = 0;

      await gate.run(() async => calls++);
      await gate.run(() async => calls++);

      expect(calls, 2);
    });

    test('失敗しても門は閉じたままにならない', () async {
      final gate = SingleFlight();
      var calls = 0;

      await expectLater(
        gate.run(() async => throw StateError('保存に失敗')),
        throwsStateError,
      );
      await gate.run(() async => calls++);

      expect(calls, 1);
    });
  });
}
