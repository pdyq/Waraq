const int kMadaniPageCount = 604;

/// The spread holding [page]. Pages pair as printed in the muṣḥaf: the opening
/// page (odd) sits on the right and the facing page (even) on the left, so
/// `(1,2)`, `(3,4)`, … — Fatiha shares its spread with the start of al-Baqarah.
int spreadIndexForPage(int page) {
  if (page < 1 || page > kMadaniPageCount) {
    throw RangeError.range(page, 1, kMadaniPageCount, 'page');
  }
  return (page - 1) ~/ 2;
}

int spreadCount() => (kMadaniPageCount + 1) ~/ 2;

/// The pages of spread [index], the odd page first so it draws on the right in
/// an RTL row.
List<int> pagesForSpreadIndex(int index) {
  if (index < 0 || index >= spreadCount()) {
    throw RangeError.range(index, 0, spreadCount() - 1, 'index');
  }
  final right = index * 2 + 1;
  final left = right + 1;
  return left > kMadaniPageCount ? [right] : [right, left];
}

int firstPageOfSpreadIndex(int index) => pagesForSpreadIndex(index).first;

int lastPageOfSpreadIndex(int index) => pagesForSpreadIndex(index).last;

bool isSpreadComplete(int index) => pagesForSpreadIndex(index).length == 2;

int nextPageNumber(int page) => page >= kMadaniPageCount ? page : page + 1;

int previousPageNumber(int page) => page <= 1 ? page : page - 1;

/// A phone in portrait reads one page; landscape and tablet-width screens
/// show the facing pair.
bool useSpreadFor(double width, double height) =>
    width > height || width >= 700;
