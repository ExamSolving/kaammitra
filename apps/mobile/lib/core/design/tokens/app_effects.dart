import 'package:flutter/painting.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';

/// The brand gradients, taken from the logo. Shadows are in AppPalette.
abstract final class AppEffects {
  static const LinearGradient brand = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[AppColors.navy, AppColors.blue],
  );

  /// The same for worker mode. White text is readable on both ends.
  static const LinearGradient worker = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFF6B2400), AppColors.orangeDeep],
  );
}
