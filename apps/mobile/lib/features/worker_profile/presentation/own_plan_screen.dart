import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/entities/plan_rights.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/work_photo.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/plan_shop.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/plan_texts.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The plan, its end, how much of it is used, and the other plans. The version
/// for Google Play shows no price and sells nothing, see `sellsPlansProvider`.
class OwnPlanScreen extends ConsumerWidget {
  const OwnPlanScreen({
    required this.onOpenHelp,
    required this.onBack,
    super.key,
  });

  final VoidCallback onOpenHelp;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: BrandAppBar(
        title: l10n.planTitle,
        actions: <Widget>[ModePill(label: l10n.workerModeLabel)],
        onBack: onBack,
      ),
      body: ref
          .watch(ownPlanProvider)
          .when(
            skipLoadingOnReload: true,
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.screen),
              child: SkeletonGroup(child: Skeleton(height: 200)),
            ),
            error: (Object error, StackTrace stack) => LoadErrorView(
              message: failureMessage(l10n, error),
              actionLabel: l10n.actionRetry,
              onAction: () => ref.invalidate(ownWorkerProvider),
            ),
            data: (PlanRights rights) {
              final WorkerProfile? profile = ref.watch(ownWorkerProvider).value;
              return rights.state == PlanState.pilot || profile == null
                  ? MessageView(
                      icon: Icons.workspace_premium_outlined,
                      message: l10n.planNothing,
                    )
                  : _Content(
                      rights: rights,
                      profile: profile,
                      photos: ref.watch(ownPhotosProvider).value,
                      onOpenHelp: onOpenHelp,
                    );
            },
          ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({
    required this.rights,
    required this.profile,
    required this.photos,
    required this.onOpenHelp,
  });

  final PlanRights rights;
  final WorkerProfile profile;
  final List<WorkPhoto>? photos;
  final VoidCallback onOpenHelp;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final int photoCount = photos?.length ?? 0;
    final int radius = profile.radiusKm ?? 0;
    int above(int used, int limit) => used > limit ? used - limit : 0;
    final int hiddenServices = above(
      profile.serviceIds.length,
      rights.limits.services,
    );
    final int hiddenPhotos = above(photoCount, rights.limits.photos);
    final List<String> less = <String>[
      if (hiddenServices > 0) l10n.planHiddenServices(hiddenServices),
      if (hiddenPhotos > 0) l10n.planHiddenPhotos(hiddenPhotos),
      if (radius > rights.limits.radiusKm)
        l10n.planShorterWay(rights.limits.radiusKm),
    ];

    return PageScroll(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.screen,
        AppSpacing.xl,
      ),
      children: <Widget>[
        BrandPanel(
          isWorker: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                planName(context, rights),
                style: text.headlineMedium?.copyWith(color: AppColors.onBrand),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                planUntil(context, rights),
                style: text.bodyLarge?.copyWith(color: AppColors.onOrangeMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (rights.state == PlanState.trial || rights.state == PlanState.grace)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: NoticeBox(
              icon: Icons.schedule,
              tone: NoticeTone.warning,
              message: rights.state == PlanState.trial
                  ? l10n.planTrialBody
                  : l10n.planGraceBody,
            ),
          ),
        SectionHeader(l10n.planUsage),
        AppCard(
          child: Column(
            spacing: AppSpacing.screen,
            children: <Widget>[
              _Usage(
                isOpen: rights.limits.hasAnyServices,
                icon: Icons.handyman_outlined,
                label: l10n.planServices,
                used: profile.serviceIds.length,
                limit: rights.limits.services,
              ),
              _Usage(
                icon: Icons.photo_library_outlined,
                label: l10n.planPhotos,
                used: photoCount,
                limit: rights.limits.photos,
              ),
              _Usage(
                isOpen: rights.limits.hasAnyDistance,
                icon: Icons.map_outlined,
                label: l10n.planDistance,
                used: radius,
                limit: rights.limits.radiusKm,
              ),
            ],
          ),
        ),
        if (less.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          NoticeBox(
            icon: Icons.visibility_off_outlined,
            tone: NoticeTone.warning,
            title: l10n.planHiddenTitle,
            message: <String>[...less, l10n.planHiddenBody].join('\n'),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        NoticeBox(
          icon: Icons.check_circle_outline,
          tone: NoticeTone.success,
          message: rights.limits.rankBoost > 0
              ? '${l10n.planAlways}\n${l10n.planRank}'
              : l10n.planAlways,
        ),
        const SizedBox(height: AppSpacing.md),
        PlanShop(profile: profile, rights: rights),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: l10n.helpTitle,
          kind: AppButtonKind.secondary,
          icon: Icons.support_agent_outlined,
          onPressed: onOpenHelp,
        ),
      ],
    );
  }
}

/// "2 of 3" with a bar. The words say everything that the bar shows.
class _Usage extends StatelessWidget {
  const _Usage({
    required this.icon,
    required this.label,
    required this.used,
    required this.limit,
    this.isOpen = false,
  });

  final IconData icon;
  final String label;
  final int used;
  final int limit;

  /// The plan sets no limit.
  final bool isOpen;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final bool isOver = used > limit;
    return Row(
      children: <Widget>[
        IconBadge(icon: icon, size: 40),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: AppSpacing.sm,
                children: <Widget>[
                  Text(
                    label,
                    style: text.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    !isOpen
                        ? l10n.planUsed(used, limit)
                        : used >= limit
                        ? l10n.planOpen
                        : l10n.planUsedOpen(used),
                    style: text.bodyMedium?.copyWith(
                      color: isOver
                          ? context.palette.warningText
                          : context.palette.inkMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    minHeight: 8,
                    value: limit == 0 ? 1 : (used / limit).clamp(0, 1),
                    color: isOver ? AppColors.amber : AppColors.orange,
                    backgroundColor: context.palette.orangeSoft,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
