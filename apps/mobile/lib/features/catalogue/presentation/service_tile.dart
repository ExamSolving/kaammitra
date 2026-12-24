import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:material_ui/material_ui.dart';

class ServiceTile extends StatelessWidget {
  const ServiceTile({required this.service, required this.onTap, super.key});

  final ServiceCategory service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String language = Localizations.localeOf(context).languageCode;
    return Semantics(
      button: true,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.md,
        ),
        child: Column(
          children: <Widget>[
            IconBadge(icon: _iconFor(service.iconKey)),
            const SizedBox(height: AppSpacing.sm),
            Text(
              service.name.resolve(language),
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: AppColors.ink),
            ),
          ],
        ),
      ),
    );
  }

  // Standard icons until a custom trade set is drawn.
  static IconData _iconFor(String key) => switch (key) {
    'electrician' => Icons.electrical_services,
    'plumber' => Icons.plumbing,
    'appliance_repair' => Icons.ac_unit,
    'two_wheeler_mechanic' => Icons.two_wheeler,
    'mason_painter' => Icons.format_paint,
    _ => Icons.handyman,
  };
}
