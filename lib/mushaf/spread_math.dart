const int kMadaniPageCount = 604;

int spreadIndexForPage(int page) {
  if (page < 1 || page > kMadaniPageCount) {
    throw RangeError.range(page, 1, kMadaniPageCount, 'page');
  }
  if (page == 1) return 0;
  return 1 + (page - 2) ~/ 2;
}

int spreadCount() => 1 + ((kMadaniPageCount - 1) / 2).ceil();

List<int> pagesForSpreadIndex(int index) {
  if (index < 0 || index >= spreadCount()) {
    throw RangeError.range(index, 0, spreadCount() - 1, 'index');
  }
  if (index == 0) return const [1];
  final right = index * 2;
  if (right >= kMadaniPageCount) return const [kMadaniPageCount];
  return [right, right + 1];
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
