import 'package:flutter/painting.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';

/// Soft navy shadows and the brand gradient, taken from the logo.
abstract final class AppEffects {
  static const List<BoxShadow> card = <BoxShadow>[
    BoxShadow(color: Color(0x0A022366), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x12022366), blurRadius: 20, offset: Offset(0, 6)),
  ];

  static const LinearGradient brand = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[AppColors.navy, AppColors.primary],
  );
}
