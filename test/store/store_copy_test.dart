import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The store copy in store_listings/ fits both stores' limits.
void main() {
  const limits = {
    'title': 30,
    'short': 80,
    'full': 4000,
    'subtitle': 30,
    'keywords': 100,
    'promo': 170,
    'notes': 500,
  };
  final languages = Directory('store_listings').listSync().whereType<Directory>().where(
        (d) => File('${d.path}/title.txt').existsSync(),
      );

  test('there is copy to check', () => expect(languages.length, greaterThanOrEqualTo(6)));

  for (final dir in languages) {
    final lang = dir.uri.pathSegments.where((s) => s.isNotEmpty).last;
    test('$lang fits', () {
      for (final MapEntry(key: field, value: limit) in limits.entries) {
        final text = File('${dir.path}/$field.txt').readAsStringSync().trimRight();
        expect(text, isNotEmpty, reason: '$lang/$field');
        // UTF-16 units: never less than what the consoles count.
        expect(text.length, lessThanOrEqualTo(limit), reason: '$lang/$field');
      }
      // Names, icons and subtitles may not use the trademark or price words.
      for (final field in ['title', 'short', 'subtitle', 'keywords']) {
        final text = File('${dir.path}/$field.txt').readAsStringSync().toLowerCase();
        expect(text, isNot(matches(RegExp('picross|nintendo|\\bfree\\b|gratis|kostenlos'))), reason: '$lang/$field');
      }
    });
  }
}
