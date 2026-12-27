import 'dart:ui';

/// Taken from the KaamMitra logo. Values must match design/tokens.json; a
/// test checks this.
abstract final class AppColors {
  static const Color primary = Color(0xFF0B4FC4);
  static const Color primarySoft = Color(0xFFEAF1FE);

  /// Darkest logo blue, for the brand panel.
  static const Color navy = Color(0xFF022366);
  static const Color onNavyMuted = Color(0xFFD6E3FF);

  /// Decoration only, such as the curve. White text on it is not readable.
  static const Color orange = Color(0xFFFE6800);

  /// Readable orange for worker mode, text and icons.
  static const Color orangeDeep = Color(0xFFB83F00);
  static const Color orangeSoft = Color(0xFFFFF1E8);

  /// Accent only. Use [ink] on top of it; white is not readable.
  static const Color amber = Color(0xFFFEA601);
  static const Color ink = Color(0xFF0B1B3F);
  static const Color inkMuted = Color(0xFF52607A);
  static const Color canvas = Color(0xFFF5F7FB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE4E9F1);
  static const Color borderStrong = Color(0xFF7C8AA3);
  static const Color success = Color(0xFF1B7F4B);
  static const Color successSoft = Color(0xFFEFF9F3);
  static const Color error = Color(0xFFC2183C);
  static const Color errorSoft = Color(0xFFFDEDF0);
  static const Color warningText = Color(0xFF8A5200);
  static const Color warningSoft = Color(0xFFFFF4DE);

  /// Outline of fields and dropdowns.
  static const Color inputBorder = Color(0xFFB9C3D3);

  /// Two quiet colours that tell the services apart.
  static const Color teal = Color(0xFF0B6E75);
  static const Color tealSoft = Color(0xFFE6F5F5);
  static const Color violet = Color(0xFF5B3FB5);
  static const Color violetSoft = Color(0xFFF0ECFB);

  static const Map<String, Color> all = <String, Color>{
    'primary': primary,
    'primarySoft': primarySoft,
    'navy': navy,
    'onNavyMuted': onNavyMuted,
    'orange': orange,
    'orangeDeep': orangeDeep,
    'orangeSoft': orangeSoft,
    'amber': amber,
    'ink': ink,
    'inkMuted': inkMuted,
    'canvas': canvas,
    'surface': surface,
    'border': border,
    'borderStrong': borderStrong,
    'success': success,
    'successSoft': successSoft,
    'error': error,
    'errorSoft': errorSoft,
    'warningText': warningText,
    'warningSoft': warningSoft,
    'inputBorder': inputBorder,
    'teal': teal,
    'tealSoft': tealSoft,
    'violet': violet,
    'violetSoft': violetSoft,
  };
}
