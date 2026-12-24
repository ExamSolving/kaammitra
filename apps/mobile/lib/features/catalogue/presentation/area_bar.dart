import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/features/catalogue/application/selected_area_controller.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the place chosen on this phone. Tapping it opens the picker.
class AreaBar extends ConsumerWidget {
  const AreaBar({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      AreaField(area: ref.watch(selectedAreaProvider), onTap: onTap);
}

/// A place, or the invitation to choose one.
class AreaField extends StatelessWidget {
  const AreaField({
    required this.area,
    required this.onTap,
    this.error,
    super.key,
  });

  final ServiceArea? area;
  final VoidCallback? onTap;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final ServiceArea? area = this.area;
    final String language = Localizations.localeOf(context).languageCode;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          button: true,
          child: AppCard(
            onTap: onTap,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screen,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: <Widget>[
                const Icon(Icons.location_on, color: AppColors.orangeDeep),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: area == null
                      ? Text(
                          l10n.areaChoose,
                          style: text.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              l10n.areaCurrent,
                              style: text.labelMedium?.copyWith(
                                color: AppColors.inkMuted,
                              ),
                            ),
                            Text(
                              area.name.resolve(language),
                              style: text.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                ),
                const Icon(Icons.expand_more, color: AppColors.inkMuted),
              ],
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              error!,
              style: text.bodyMedium?.copyWith(color: AppColors.error),
            ),
          ),
      ],
    );
  }
}
