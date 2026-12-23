import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/catalogue/presentation/service_tile.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class CustomerHomeScreen extends ConsumerWidget {
  const CustomerHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final AsyncValue<List<ServiceCategory>> services = ref.watch(
      activeServicesProvider,
    );

    return Scaffold(
      appBar: const BrandAppBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            BrandHero(title: l10n.homeHeroTitle, body: l10n.tagline),
            const SizedBox(height: AppSpacing.xl),
            Text(l10n.homeServicesTitle, style: text.titleLarge),
            const SizedBox(height: AppSpacing.md),
            services.when(
              loading: () => const SkeletonGroup(
                child: _TileGrid(
                  tiles: <Widget>[
                    Skeleton(height: _tileHeight),
                    Skeleton(height: _tileHeight),
                    Skeleton(height: _tileHeight),
                    Skeleton(height: _tileHeight),
                    Skeleton(height: _tileHeight),
                  ],
                ),
              ),
              error: (Object error, StackTrace stack) => MessageView(
                icon: Icons.cloud_off_outlined,
                message: failureMessage(l10n, error),
                actionLabel: l10n.actionRetry,
                onAction: () => ref.invalidate(activeServicesProvider),
              ),
              data: (List<ServiceCategory> items) => items.isEmpty
                  ? MessageView(
                      icon: Icons.handyman_outlined,
                      message: l10n.homeServicesEmpty,
                    )
                  : _TileGrid(
                      tiles: <Widget>[
                        for (final ServiceCategory service in items)
                          ServiceTile(service: service),
                      ],
                    ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(l10n.homeHowTitle, style: text.titleLarge),
            const SizedBox(height: AppSpacing.md),
            const _HowItWorks(),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

const double _tileHeight = 124;

/// Rows of equal height. A last row with two or more tiles fills the width.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    // Larger text gets fewer, wider tiles, so words are not broken.
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    final int columns = switch (textScale) {
      > 1.7 => 1,
      > 1.25 => 2,
      _ => 3,
    };

    return Column(
      children: <Widget>[
        for (int start = 0; start < tiles.length; start += columns) ...<Widget>[
          if (start > 0) const SizedBox(height: AppSpacing.md),
          _row(start, columns),
        ],
      ],
    );
  }

  Widget _row(int start, int columns) {
    final List<Widget> items = tiles.skip(start).take(columns).toList();
    final int empty = items.length == 1 ? columns - 1 : 0;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < items.length + empty; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: AppSpacing.md),
            Expanded(
              child: i < items.length ? items[i] : const SizedBox.shrink(),
            ),
          ],
        ],
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<(IconData, String, String)> steps = <(IconData, String, String)>[
      (Icons.touch_app_outlined, l10n.howChooseTitle, l10n.howChooseBody),
      (Icons.verified_user_outlined, l10n.howTalkTitle, l10n.howTalkBody),
      (Icons.task_alt, l10n.howDoneTitle, l10n.howDoneBody),
    ];
    final TextTheme text = Theme.of(context).textTheme;

    return AppCard(
      child: Column(
        children: <Widget>[
          for (final (int index, (IconData, String, String) step)
              in steps.indexed) ...<Widget>[
            if (index > 0) const SizedBox(height: AppSpacing.screen),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                IconBadge(
                  icon: step.$1,
                  size: 44,
                  color: AppColors.orangeDeep,
                  background: AppColors.orangeSoft,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        step.$2,
                        style: text.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        step.$3,
                        style: text.bodyMedium?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
