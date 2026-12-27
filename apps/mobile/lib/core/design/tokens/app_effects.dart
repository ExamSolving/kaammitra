import 'package:flutter/painting.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';

/// Soft navy shadows and the brand gradients, taken from the logo.
abstract final class AppEffects {
  /// Cards lie almost flat on the page; a thin line gives them their edge.
  static const List<BoxShadow> card = <BoxShadow>[
    BoxShadow(color: Color(0x0D022366), blurRadius: 16, offset: Offset(0, 4)),
  ];

  /// Things that float above the page: search field, panels.
  static const List<BoxShadow> raised = <BoxShadow>[
    BoxShadow(color: Color(0x1F022366), blurRadius: 24, offset: Offset(0, 8)),
  ];

  /// Bars at the bottom edge throw their shadow upwards.
  static const List<BoxShadow> bar = <BoxShadow>[
    BoxShadow(color: Color(0x14022366), blurRadius: 20, offset: Offset(0, -4)),
  ];

  static const LinearGradient brand = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[AppColors.navy, AppColors.primary],
  );

  /// The same for worker mode. White text is readable on both ends.
  static const LinearGradient worker = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFF6B2400), AppColors.orangeDeep],
  );
}
