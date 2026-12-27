import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Symbol and colours of a service, the same on every page.
class ServiceLook {
  const ServiceLook._(
    this.icon,
    this.color,
    this.background, {
    required this.sign,
    this.onSign = AppColors.surface,
  });

  /// [key] is the `iconKey` of the service.
  factory ServiceLook.of(String key) => switch (key) {
    'electrician' => const ServiceLook._(
      Icons.bolt,
      AppColors.warningText,
      AppColors.warningSoft,
      sign: <Color>[Color(0xFFFFC44D), AppColors.amber],
      onSign: AppColors.ink,
    ),
    'plumber' => const ServiceLook._(
      Icons.plumbing,
      AppColors.primary,
      AppColors.primarySoft,
      sign: <Color>[Color(0xFF3B7BEA), AppColors.primary],
    ),
    'appliance_repair' => const ServiceLook._(
      Icons.ac_unit,
      AppColors.teal,
      AppColors.tealSoft,
      sign: <Color>[Color(0xFF1E97A0), AppColors.teal],
    ),
    'two_wheeler_mechanic' => const ServiceLook._(
      Icons.two_wheeler,
      AppColors.violet,
      AppColors.violetSoft,
      sign: <Color>[Color(0xFF8266DB), AppColors.violet],
    ),
    'mason_painter' => const ServiceLook._(
      Icons.format_paint,
      AppColors.orangeDeep,
      AppColors.orangeSoft,
      sign: <Color>[Color(0xFFE5631C), AppColors.orangeDeep],
    ),
    _ => const ServiceLook._(
      Icons.handyman,
      AppColors.primary,
      AppColors.primarySoft,
      sign: <Color>[Color(0xFF3B7BEA), AppColors.primary],
    ),
  };

  final IconData icon;
  final Color color;
  final Color background;

  /// Lighter and full colour of the sign on large cards, and what stands on it.
  final List<Color> sign;
  final Color onSign;
}
