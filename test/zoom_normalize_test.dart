import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/mushaf/zoom_normalize.dart';

void main() {
  group('normalizeZoomFactor', () {
    test('leaves normal pages alone', () {
      expect(
        normalizeZoomFactor(
          lineSpacing: 35.85,
          inkWidth: 380,
          viewportWidth: 402,
        ),
        1,
      );
    });

    test('lifts the surah-opening pages to the normal line step', () {
      final factor = normalizeZoomFactor(
        lineSpacing: 28.45,
        inkWidth: 250,
        viewportWidth: 402,
      );
      expect(factor, closeTo(35.8 / 28.45, 0.001));
      expect(factor, lessThanOrEqualTo(1.3));
    });

    test('clamps so the widest ink still fits the viewport', () {
      final factor = normalizeZoomFactor(
        lineSpacing: 20,
        inkWidth: 320,
        viewportWidth: 402,
      );
      expect(factor, closeTo((402 - 10) / 320, 0.001));
    });

    test('never shrinks and never exceeds the ceiling', () {
      expect(
        normalizeZoomFactor(
          lineSpacing: 80,
          inkWidth: 100,
          viewportWidth: 402,
        ),
        1,
      );
      expect(
        normalizeZoomFactor(
          lineSpacing: 1,
          inkWidth: 10,
          viewportWidth: 402,
        ),
        1.3,
      );
    });

    test('ignores missing ink or viewport measurements', () {
      expect(
        normalizeZoomFactor(
          lineSpacing: 28.45,
          inkWidth: 0,
          viewportWidth: 402,
        ),
        closeTo(35.8 / 28.45, 0.001),
      );
    });
  });
}
