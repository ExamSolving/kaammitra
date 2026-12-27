import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/select_field.dart';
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

/// The same for the top of the home page: one quiet line without a box.
class AreaLine extends ConsumerWidget {
  const AreaLine({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final ServiceArea? area = ref.watch(selectedAreaProvider);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            children: <Widget>[
              const IconBadge(
                icon: Icons.location_on,
                size: 40,
                color: AppColors.orangeDeep,
                background: AppColors.orangeSoft,
              ),
              const SizedBox(width: AppSpacing.md),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (area != null)
                      Text(
                        l10n.areaCurrent,
                        style: text.labelMedium?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                      ),
                    Text(
                      area?.name.resolve(
                            Localizations.localeOf(context).languageCode,
                          ) ??
                          l10n.areaChoose,
                      style: text.titleMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: AppColors.inkMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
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
    return SelectBox(
      icon: Icons.location_on,
      iconColor: AppColors.orangeDeep,
      caption: l10n.areaCurrent,
      value: area?.name.resolve(Localizations.localeOf(context).languageCode),
      hint: l10n.areaChoose,
      error: error,
      onTap: onTap,
    );
  }
}
