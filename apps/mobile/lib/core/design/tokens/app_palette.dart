import 'package:material_ui/material_ui.dart';

/// The colours that change between the light and the dark theme. Widgets use
/// `context.palette`, so a page needs no code of its own for dark mode. Values
/// must match design/tokens.json; a test checks this and the contrast.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.primary,
    required this.primarySoft,
    required this.orangeDeep,
    required this.orangeSoft,
    required this.ink,
    required this.inkMuted,
    required this.canvas,
    required this.surface,
    required this.border,
    required this.borderStrong,
    required this.success,
    required this.successSoft,
    required this.error,
    required this.errorSoft,
    required this.warningText,
    required this.warningSoft,
    required this.inputBorder,
    required this.teal,
    required this.tealSoft,
    required this.violet,
    required this.violetSoft,
    required this.primaryFill,
    required this.orangeFill,
    required this.errorFill,
    required this.onAccent,
    required this.sheet,
    required this.notice,
    required this.shadow,
  });

  static const AppPalette light = AppPalette(
    primary: Color(0xFF0B4FC4),
    primarySoft: Color(0xFFEAF1FE),
    orangeDeep: Color(0xFFB83F00),
    orangeSoft: Color(0xFFFFF1E8),
    ink: Color(0xFF0B1B3F),
    inkMuted: Color(0xFF52607A),
    canvas: Color(0xFFF5F7FB),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFE4E9F1),
    borderStrong: Color(0xFF7C8AA3),
    success: Color(0xFF1B7F4B),
    successSoft: Color(0xFFEFF9F3),
    error: Color(0xFFC2183C),
    errorSoft: Color(0xFFFDEDF0),
    warningText: Color(0xFF8A5200),
    warningSoft: Color(0xFFFFF4DE),
    inputBorder: Color(0xFFB9C3D3),
    teal: Color(0xFF0B6E75),
    tealSoft: Color(0xFFE6F5F5),
    violet: Color(0xFF5B3FB5),
    violetSoft: Color(0xFFF0ECFB),
    primaryFill: Color(0xFF0B4FC4),
    orangeFill: Color(0xFFB83F00),
    errorFill: Color(0xFFC2183C),
    onAccent: Color(0xFFFFFFFF),
    sheet: Color(0xFFFFFFFF),
    notice: Color(0xFF0B1B3F),
    shadow: Color(0xFF022366),
  );

  static const AppPalette dark = AppPalette(
    primary: Color(0xFF8FB6FF),
    primarySoft: Color(0xFF182D57),
    orangeDeep: Color(0xFFFF9D66),
    orangeSoft: Color(0xFF3D2418),
    ink: Color(0xFFEAF0FC),
    inkMuted: Color(0xFFA7B5D1),
    canvas: Color(0xFF0A1224),
    surface: Color(0xFF131E36),
    border: Color(0xFF243250),
    borderStrong: Color(0xFF7384A6),
    success: Color(0xFF5FD39A),
    successSoft: Color(0xFF12342C),
    error: Color(0xFFFF8FA3),
    errorSoft: Color(0xFF40192A),
    warningText: Color(0xFFFFC766),
    warningSoft: Color(0xFF3A2C14),
    inputBorder: Color(0xFF3A4B6E),
    teal: Color(0xFF5CCBD2),
    tealSoft: Color(0xFF10343B),
    violet: Color(0xFFBBA8FF),
    violetSoft: Color(0xFF2B2553),
    primaryFill: Color(0xFF2A66DC),
    orangeFill: Color(0xFFC44A08),
    errorFill: Color(0xFFCF2A4C),
    onAccent: Color(0xFF0A1224),
    sheet: Color(0xFF18243F),
    notice: Color(0xFF2A3A5E),
    shadow: Color(0xFF000000),
  );

  /// Blue for text, icons and thin lines.
  final Color primary;
  final Color primarySoft;

  /// Orange for text, icons and thin lines, mostly in worker mode.
  final Color orangeDeep;
  final Color orangeSoft;
  final Color ink;
  final Color inkMuted;
  final Color canvas;
  final Color surface;
  final Color border;

  /// Edge of checkboxes and small signs.
  final Color borderStrong;
  final Color success;
  final Color successSoft;
  final Color error;
  final Color errorSoft;
  final Color warningText;
  final Color warningSoft;

  /// Outline of fields and dropdowns.
  final Color inputBorder;

  /// Two quiet colours that tell the services apart.
  final Color teal;
  final Color tealSoft;
  final Color violet;
  final Color violetSoft;

  /// Filled areas with white words on them, such as the main button.
  final Color primaryFill;
  final Color orangeFill;
  final Color errorFill;

  /// On areas filled with [primary] or [orangeDeep], such as a tick.
  final Color onAccent;

  /// Dialogs and sheets, which lie above the cards.
  final Color sheet;

  /// The short message at the lower edge. White words stand on it.
  final Color notice;
  final Color shadow;

  bool get isDark => canvas.computeLuminance() < 0.5;

  Map<String, Color> get all => <String, Color>{
    'primary': primary,
    'primarySoft': primarySoft,
    'orangeDeep': orangeDeep,
    'orangeSoft': orangeSoft,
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
    'primaryFill': primaryFill,
    'orangeFill': orangeFill,
    'errorFill': errorFill,
    'onAccent': onAccent,
    'sheet': sheet,
    'notice': notice,
    'shadow': shadow,
  };

  /// Cards lie almost flat on the page; a thin line gives them their edge.
  List<BoxShadow> get cardShadow => <BoxShadow>[
    BoxShadow(
      color: shadow.withValues(alpha: isDark ? 0.2 : 0.05),
      blurRadius: 16,
      offset: const Offset(0, 4),
    ),
  ];

  /// Things that float above the page, such as the brand panel.
  List<BoxShadow> get raisedShadow => <BoxShadow>[
    BoxShadow(
      color: shadow.withValues(alpha: isDark ? 0.4 : 0.12),
      blurRadius: 24,
      offset: const Offset(0, 8),
    ),
  ];

  /// Bars at the bottom edge throw their shadow upwards.
  List<BoxShadow> get barShadow => <BoxShadow>[
    BoxShadow(
      color: shadow.withValues(alpha: isDark ? 0.4 : 0.08),
      blurRadius: 20,
      offset: const Offset(0, -4),
    ),
  ];

  /// Each theme is one fixed set, so nothing else asks for a mixed copy.
  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) {
      return this;
    }
    Color mix(Color from, Color to) => Color.lerp(from, to, t)!;
    return AppPalette(
      primary: mix(primary, other.primary),
      primarySoft: mix(primarySoft, other.primarySoft),
      orangeDeep: mix(orangeDeep, other.orangeDeep),
      orangeSoft: mix(orangeSoft, other.orangeSoft),
      ink: mix(ink, other.ink),
      inkMuted: mix(inkMuted, other.inkMuted),
      canvas: mix(canvas, other.canvas),
      surface: mix(surface, other.surface),
      border: mix(border, other.border),
      borderStrong: mix(borderStrong, other.borderStrong),
      success: mix(success, other.success),
      successSoft: mix(successSoft, other.successSoft),
      error: mix(error, other.error),
      errorSoft: mix(errorSoft, other.errorSoft),
      warningText: mix(warningText, other.warningText),
      warningSoft: mix(warningSoft, other.warningSoft),
      inputBorder: mix(inputBorder, other.inputBorder),
      teal: mix(teal, other.teal),
      tealSoft: mix(tealSoft, other.tealSoft),
      violet: mix(violet, other.violet),
      violetSoft: mix(violetSoft, other.violetSoft),
      primaryFill: mix(primaryFill, other.primaryFill),
      orangeFill: mix(orangeFill, other.orangeFill),
      errorFill: mix(errorFill, other.errorFill),
      onAccent: mix(onAccent, other.onAccent),
      sheet: mix(sheet, other.sheet),
      notice: mix(notice, other.notice),
      shadow: mix(shadow, other.shadow),
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}
