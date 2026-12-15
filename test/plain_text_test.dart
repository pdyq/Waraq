import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/content/plain_text.dart';

void main() {
  test('leaves plain text alone', () {
    expect(plainText('Allah - there is no deity except Him.'), 
        'Allah - there is no deity except Him.');
  });

  test('strips tags and turns breaks into newlines', () {
    expect(
      plainText('<h2>Virtue</h2><p>First line<br/>Second</p>'),
      'Virtue\nFirst line\nSecond',
    );
  });

  test('decodes common entities', () {
    expect(plainText('A &amp; B &lt; C&nbsp;D'), 'A & B < C D');
  });

  test('collapses runs of blank lines', () {
    expect(plainText('<p>One</p><p></p><p></p><p>Two</p>'), 'One\n\nTwo');
  });
}
