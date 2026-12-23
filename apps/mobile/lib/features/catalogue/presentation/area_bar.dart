import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/features/catalogue/application/selected_area_controller.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the chosen place. Tapping it opens the picker.
class AreaBar extends ConsumerWidget {
  const AreaBar({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final ServiceArea? area = ref.watch(selectedAreaProvider);
    final String language = Localizations.localeOf(context).languageCode;

    return Semantics(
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
    );
  }
}
