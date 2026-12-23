import 'dart:ui';

/// Values must match design/tokens.json; a test checks this.
abstract final class AppColors {
  static const Color primary = Color(0xFF1746A2);
  static const Color primarySoft = Color(0xFFEAF0FC);
  static const Color teal = Color(0xFF0B7A75);
  static const Color tealSoft = Color(0xFFE4F4F3);

  /// Accent only. Use [ink] on top of it; white is not readable.
  static const Color amber = Color(0xFFF5A623);
  static const Color ink = Color(0xFF14213D);
  static const Color inkMuted = Color(0xFF52607A);
  static const Color canvas = Color(0xFFF7F9FC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFD9E0EA);
  static const Color borderStrong = Color(0xFF7C8AA3);
  static const Color success = Color(0xFF1B7F4B);
  static const Color successSoft = Color(0xFFEFF9F3);
  static const Color error = Color(0xFFC0312B);
  static const Color errorSoft = Color(0xFFFDEEED);
  static const Color warningText = Color(0xFF8A5200);
  static const Color warningSoft = Color(0xFFFFF4DE);

  static const Map<String, Color> all = <String, Color>{
    'primary': primary,
    'primarySoft': primarySoft,
    'teal': teal,
    'tealSoft': tealSoft,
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
  };
}
