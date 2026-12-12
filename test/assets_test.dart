import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('mushaf assets are bundled', () async {
    final atlas = await rootBundle.load('assets/qvp/atlas.qva');
    expect(atlas.lengthInBytes, greaterThan(1000));

    for (final page in [1, 2, 305, 604]) {
      final name = page.toString().padLeft(3, '0');
      final data = await rootBundle.load('assets/qvp/pages/$name.qvp');
      expect(data.lengthInBytes, greaterThan(1000), reason: 'page $page');
    }
  });
}
