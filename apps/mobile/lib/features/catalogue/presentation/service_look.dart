import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:material_ui/material_ui.dart';

/// Symbol and colours of a service, the same on every page.
class ServiceLook {
  const ServiceLook._(
    this.icon,
    this.color,
    this.background, {
    required this.sign,
    this.onSign = AppColors.onBrand,
  });

  /// [key] is the `iconKey` of the service.
  factory ServiceLook.of(String key, AppPalette palette) => switch (key) {
    'electrician' => ServiceLook._(
      Icons.bolt,
      palette.warningText,
      palette.warningSoft,
      sign: const <Color>[Color(0xFFFFC44D), AppColors.amber],
      onSign: AppColors.onAmber,
    ),
    'plumber' => ServiceLook._(
      Icons.plumbing,
      palette.primary,
      palette.primarySoft,
      sign: const <Color>[Color(0xFF3B7BEA), AppColors.blue],
    ),
    'appliance_repair' => ServiceLook._(
      Icons.ac_unit,
      palette.teal,
      palette.tealSoft,
      sign: const <Color>[Color(0xFF1E97A0), Color(0xFF0B6E75)],
    ),
    'two_wheeler_mechanic' => ServiceLook._(
      Icons.two_wheeler,
      palette.violet,
      palette.violetSoft,
      sign: const <Color>[Color(0xFF8266DB), Color(0xFF5B3FB5)],
    ),
    'mason_painter' => ServiceLook._(
      Icons.format_paint,
      palette.orangeDeep,
      palette.orangeSoft,
      sign: const <Color>[Color(0xFFE5631C), AppColors.orangeDeep],
    ),
    _ => ServiceLook._(
      Icons.handyman,
      palette.primary,
      palette.primarySoft,
      sign: const <Color>[Color(0xFF3B7BEA), AppColors.blue],
    ),
  };

  final IconData icon;
  final Color color;
  final Color background;

  /// Lighter and full colour of the sign on large cards, and what stands on it.
  final List<Color> sign;
  final Color onSign;
}
