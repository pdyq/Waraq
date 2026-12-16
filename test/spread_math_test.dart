import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/mushaf/spread_math.dart';

void main() {
  group('spreadCount', () {
    test('covers 604 pages with 302 spreads', () {
      expect(kMadaniPageCount, 604);
      expect(spreadCount(), 302);
    });

    test('every page appears exactly once', () {
      final seen = <int>{};
      for (var index = 0; index < spreadCount(); index++) {
        for (final page in pagesForSpreadIndex(index)) {
          expect(seen.add(page), isTrue, reason: 'page $page repeated');
        }
      }
      expect(seen.length, kMadaniPageCount);
      expect(seen.reduce((a, b) => a < b ? a : b), 1);
      expect(seen.reduce((a, b) => a > b ? a : b), kMadaniPageCount);
    });
  });

  group('pairing', () {
    test('Fatiha shares the first spread with al-Baqarah', () {
      expect(spreadIndexForPage(1), 0);
      expect(spreadIndexForPage(2), 0);
      expect(pagesForSpreadIndex(0), [1, 2]);
    });

    test('pages 3 and 4 form the next spread', () {
      expect(spreadIndexForPage(3), 1);
      expect(spreadIndexForPage(4), 1);
      expect(pagesForSpreadIndex(1), [3, 4]);
    });

    test('the odd page sits on the right in the final spread', () {
      expect(pagesForSpreadIndex(300), [601, 602]);
      expect(pagesForSpreadIndex(301), [603, 604]);
    });

    test('round trips for every page', () {
      for (var page = 1; page <= kMadaniPageCount; page++) {
        final index = spreadIndexForPage(page);
        expect(pagesForSpreadIndex(index).contains(page), isTrue);
      }
    });
  });

  group('bounds', () {
    test('rejects pages outside 1..604', () {
      expect(() => spreadIndexForPage(0), throwsRangeError);
      expect(() => spreadIndexForPage(605), throwsRangeError);
    });

    test('rejects spread indices outside range', () {
      expect(() => pagesForSpreadIndex(-1), throwsRangeError);
      expect(() => pagesForSpreadIndex(spreadCount()), throwsRangeError);
    });
  });

  group('useSpreadFor', () {
    test('phone portrait is single page', () {
      expect(useSpreadFor(402, 874), isFalse);
      expect(useSpreadFor(430, 932), isFalse);
    });

    test('phone landscape is a spread', () {
      expect(useSpreadFor(874, 402), isTrue);
    });

    test('tablet portrait is single page', () {
      expect(useSpreadFor(834, 1112), isFalse);
      expect(useSpreadFor(820, 1180), isFalse);
    });

    test('tablet landscape is a spread', () {
      expect(useSpreadFor(1112, 834), isTrue);
    });
  });

  test('neighbouring page helpers clamp', () {
    expect(nextPageNumber(1), 2);
    expect(nextPageNumber(604), 604);
    expect(previousPageNumber(1), 1);
    expect(previousPageNumber(604), 603);
  });
}
