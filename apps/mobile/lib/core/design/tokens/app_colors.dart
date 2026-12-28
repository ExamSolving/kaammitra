import 'dart:ui';

/// Colours of the KaamMitra logo that stay the same in light and dark. All
/// others change with the theme and come from `context.palette`. Values must
/// match design/tokens.json; a test checks this.
abstract final class AppColors {
  /// Darkest logo blue, for the brand panel.
  static const Color navy = Color(0xFF022366);
  static const Color blue = Color(0xFF0B4FC4);

  /// Words on the brand panel and on photos.
  static const Color onBrand = Color(0xFFFFFFFF);
  static const Color onNavyMuted = Color(0xFFD6E3FF);
  static const Color onOrangeMuted = Color(0xFFFFF1E8);

  /// Decoration only, such as the curve. White text on it is not readable.
  static const Color orange = Color(0xFFFE6800);
  static const Color orangeDeep = Color(0xFFB83F00);

  /// Accent only. Use [onAmber] on top of it; white is not readable.
  static const Color amber = Color(0xFFFEA601);
  static const Color onAmber = Color(0xFF0B1B3F);

  static const Map<String, Color> all = <String, Color>{
    'navy': navy,
    'blue': blue,
    'onBrand': onBrand,
    'onNavyMuted': onNavyMuted,
    'onOrangeMuted': onOrangeMuted,
    'orange': orange,
    'orangeDeep': orangeDeep,
    'amber': amber,
    'onAmber': onAmber,
  };
}
