import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// iOS draws these characters as color emoji, whatever the font and even with
/// the text variation selector. Draw a glyph (PlayGlyph) instead.
void main() {
  test('no UI string uses a character that iOS turns into an emoji', () {
    final emoji = RegExp(
      r'[\u203C\u2049\u2122\u2139\u2194-\u2199\u21A9\u21AA\u231A\u231B\u23E9-\u23FA\u25AA\u25AB\u25B6\u25C0'
      r'\u25FB-\u25FE\u2600-\u27BF\u2934\u2935\u2B05-\u2B07\u2B1B\u2B1C\u2B50\u2B55\uFE0E\uFE0F]'
      r'|\\u\{?(25B6|25C0|FE0E|FE0F)',
      caseSensitive: false,
    );
    final found = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (emoji.hasMatch(lines[i])) found.add('${f.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
    expect(found, isEmpty);
  });
}
