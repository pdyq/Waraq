import 'package:flutter_test/flutter_test.dart';
import 'package:paper_curl/paper_curl.dart';

void main() {
  test('curl ignores finger noise inside the deadzone', () {
    const touch = Offset(100, 100);
    for (final jitter in const [
      Offset(0.5, -0.5),
      Offset(2, 2),
      Offset(-2.5, 0),
      Offset(0, 1.5),
    ]) {
      expect(applyCurlDragDeadzone(touch, touch + jitter), isNull);
    }
  });

  test('curl follows beyond the deadzone with the deadzone as lag', () {
    expect(
      applyCurlDragDeadzone(const Offset(100, 100), const Offset(110, 100)),
      const Offset(107, 100),
    );
    expect(
      applyCurlDragDeadzone(const Offset(100, 100), const Offset(100, 90)),
      const Offset(100, 93),
    );
  });

  test('resting finger jitter never accumulates into motion', () {
    var touch = const Offset(100, 100);
    const start = Offset(100, 100);
    for (var i = 0; i < 20; i++) {
      final target = start + Offset(i.isEven ? 2.5 : -2.5, i % 3 - 1);
      final next = applyCurlDragDeadzone(touch, target);
      if (next != null) touch = next;
    }
    expect(touch, start);
  });
}
