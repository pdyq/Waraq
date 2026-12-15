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

  group('InkBounds', () {
    test('union spans both boxes', () {
      const words = InkBounds(left: 20, top: 120, right: 360, bottom: 600);
      const header = InkBounds(left: 30, top: 60, right: 350, bottom: 100);

      final both = words.union(header);

      expect(both.left, 20);
      expect(both.top, 60);
      expect(both.right, 360);
      expect(both.bottom, 600);
    });

    test('centring includes the surah name, raising the centre', () {
      const wordsOnly = InkBounds(left: 20, top: 120, right: 360, bottom: 600);
      const withHeader = InkBounds(left: 20, top: 40, right: 360, bottom: 600);

      // The word-only centre (360) sits below the combined centre (320).
      expect(wordsOnly.centerY, 360);
      expect(withHeader.centerY, 320);
    });
  });

  group('centeredView', () {
    test('puts the ink centre at the viewport centre', () {
      const bounds = InkBounds(left: 20, top: 60, right: 360, bottom: 600);
      final view = centeredView(
        scale: 1.25,
        bounds: bounds,
        viewportWidth: 402,
        viewportHeight: 874,
      );

      final x = view.offsetX + view.scale * bounds.centerX;
      final y = view.offsetY + view.scale * bounds.centerY;
      expect(x, closeTo(201, 1e-9));
      expect(y, closeTo(437, 1e-9));
    });

    test('is a no-op shift when the ink already fills the centre at fit scale', () {
      const bounds = InkBounds(left: 0, top: 100, right: 400, bottom: 700);
      final view = centeredView(
        scale: 1,
        bounds: bounds,
        viewportWidth: 400,
        viewportHeight: 800,
      );

      expect(view.offsetX, closeTo(0, 1e-9));
      expect(view.offsetY, closeTo(0, 1e-9));
    });
  });
}
