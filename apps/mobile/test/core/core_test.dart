import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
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
        _readJson('../../design/tokens.json')['app']! as Map<String, Object?>;
    for (final (String name, Map<String, Color> colors)
        in <(String, Map<String, Color>)>[
          ('fixed', AppColors.all),
          ('light', AppPalette.light.all),
          ('dark', AppPalette.dark.all),
        ]) {
      expect(
        tokens[name],
        colors.map(
          (String key, Color color) => MapEntry<String, String>(
            key,
            '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
          ),
        ),
        reason: name,
      );
    }
  });

  test('words are readable in the light and in the dark theme', () {
    double contrast(Color one, Color two) {
      final double a = one.computeLuminance();
      final double b = two.computeLuminance();
      return a > b ? (a + 0.05) / (b + 0.05) : (b + 0.05) / (a + 0.05);
    }

    for (final AppPalette p in <AppPalette>[
      AppPalette.light,
      AppPalette.dark,
    ]) {
      final List<(Color, Color)> pairs = <(Color, Color)>[
        for (final Color page in <Color>[p.canvas, p.surface, p.sheet])
          for (final Color word in <Color>[
            p.ink,
            p.inkMuted,
            p.primary,
            p.orangeDeep,
            p.error,
          ])
            (word, page),
        (p.primary, p.primarySoft),
        (p.orangeDeep, p.orangeSoft),
        (p.success, p.successSoft),
        (p.error, p.errorSoft),
        (p.warningText, p.warningSoft),
        (p.teal, p.tealSoft),
        (p.violet, p.violetSoft),
        (p.onAccent, p.primary),
        (p.onAccent, p.orangeDeep),
        for (final Color fill in <Color>[
          p.primaryFill,
          p.orangeFill,
          p.errorFill,
          p.notice,
        ])
          (AppColors.onBrand, fill),
      ];
      for (final (Color word, Color behind) in pairs) {
        expect(
          contrast(word, behind),
          greaterThanOrEqualTo(4.5),
          reason: '${p.isDark ? 'dark' : 'light'}: $word on $behind',
        );
      }
    }
  });

  test('Hindi and English have the same text keys', () {
    Set<String> keys(String path) => _readJson(
      path,
    ).keys.where((String key) => !key.startsWith('@')).toSet();
    expect(keys('lib/l10n/app_hi.arb'), keys('lib/l10n/app_en.arb'));
  });
}
