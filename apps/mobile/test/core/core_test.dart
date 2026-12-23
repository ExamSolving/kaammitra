import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/utils/money.dart';

Map<String, Object?> _readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;

void main() {
  test('paise are shown as rupees with Indian grouping', () {
    expect(formatPaise(19900), '₹199');
    expect(formatPaise(9950), '₹99.50');
    expect(formatPaise(12345600), '₹1,23,456');
  });

  test('missing languages fall back to Hindi and then English', () {
    const LocalizedText both = LocalizedText(<String, String>{
      'en': 'Plumber',
      'hi': 'प्लंबर',
    });
    const LocalizedText english = LocalizedText(<String, String>{
      'en': 'Plumber',
    });
    expect(both.resolve('en'), 'Plumber');
    expect(both.resolve('bn'), 'प्लंबर');
    expect(english.resolve('hi'), 'Plumber');
  });

  test('colours match design/tokens.json', () {
    final Map<String, Object?> tokens =
        _readJson('../../design/tokens.json')['color']! as Map<String, Object?>;
    expect(AppColors.all.keys.toSet(), tokens.keys.toSet());
    for (final MapEntry<String, Color> entry in AppColors.all.entries) {
      final String hex = (tokens[entry.key]! as String).substring(1);
      expect(
        entry.value.toARGB32(),
        int.parse('FF$hex', radix: 16),
        reason: entry.key,
      );
    }
  });

  test('Hindi and English have the same text keys', () {
    Set<String> keys(String path) => _readJson(
      path,
    ).keys.where((String key) => !key.startsWith('@')).toSet();
    expect(keys('lib/l10n/app_hi.arb'), keys('lib/l10n/app_en.arb'));
  });
}
