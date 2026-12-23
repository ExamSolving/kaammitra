import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:material_ui/material_ui.dart';

class ServiceTile extends StatelessWidget {
  const ServiceTile({required this.service, super.key});

  final ServiceCategory service;

  @override
  Widget build(BuildContext context) {
    final String language = Localizations.localeOf(context).languageCode;
    return Container(
      constraints: const BoxConstraints(minHeight: 112),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            _iconFor(service.iconKey),
            size: 32,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            service.name.resolve(language),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  // Stand-ins until the custom trade icons are drawn in M01.
  static IconData _iconFor(String key) => switch (key) {
    'electrician' => Icons.electrical_services,
    'plumber' => Icons.plumbing,
    'appliance_repair' => Icons.ac_unit,
    'two_wheeler_mechanic' => Icons.two_wheeler,
    'mason_painter' => Icons.format_paint,
    _ => Icons.handyman,
  };
}
