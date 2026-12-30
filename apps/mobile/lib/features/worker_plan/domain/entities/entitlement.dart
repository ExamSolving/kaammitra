import 'package:kaammitra_mobile/core/config/plan_settings.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';

/// The plan that a worker has or had. Written only by the backend.
class Entitlement {
  const Entitlement({
    this.tier = '',
    required this.name,
    required this.limits,
    required this.validUntil,
    required this.graceUntil,
  });

  /// For example `starter`.
  final String tier;
  final LocalizedText name;
  final PlanLimits limits;
  final DateTime validUntil;

  /// Some days with full benefits after the end.
  final DateTime graceUntil;
}
