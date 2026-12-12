import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/mushaf/spread_math.dart';

void main() {
  group('spreadCount', () {
    test('covers 604 pages with 303 spreads', () {
      expect(kMadaniPageCount, 604);
      expect(spreadCount(), 303);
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
    test('page 1 is alone', () {
      expect(pagesForSpreadIndex(0), [1]);
    });

    test('page 2 and 3 form the first spread', () {
      expect(spreadIndexForPage(2), 1);
      expect(spreadIndexForPage(3), 1);
      expect(pagesForSpreadIndex(1), [2, 3]);
    });

    test('even page sits on the right in the final spread', () {
      expect(pagesForSpreadIndex(301), [602, 603]);
      expect(pagesForSpreadIndex(302), [604]);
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

    test('tablet portrait is a spread', () {
      expect(useSpreadFor(834, 1112), isTrue);
    });
  });

  test('neighbouring page helpers clamp', () {
    expect(nextPageNumber(1), 2);
    expect(nextPageNumber(604), 604);
    expect(previousPageNumber(1), 1);
    expect(previousPageNumber(604), 603);
  });
}
