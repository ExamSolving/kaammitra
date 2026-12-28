import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_avatar.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/localization/former_user.dart';
import 'package:kaammitra_mobile/features/support/application/support_providers.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/report.dart';
import 'package:kaammitra_mobile/features/support/presentation/widgets/unblock_button.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Everybody whom this person blocked.
class BlockedScreen extends ConsumerWidget {
  const BlockedScreen({required this.onBack, super.key});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: BrandAppBar(title: l10n.blockedTitle, onBack: onBack),
      body: ref
          .watch(blockedPeopleProvider)
          .when(
            skipLoadingOnReload: true,
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.screen),
              child: SkeletonGroup(child: Skeleton(height: 80)),
            ),
            error: (Object error, StackTrace stack) => LoadErrorView(
              message: failureMessage(l10n, error),
              actionLabel: l10n.actionRetry,
              onAction: () => ref.invalidate(blockedPeopleProvider),
            ),
            data: (List<BlockedPerson> people) => people.isEmpty
                ? MessageView(icon: Icons.block, message: l10n.blockedNone)
                : PageScroll(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screen,
                      AppSpacing.xs,
                      AppSpacing.screen,
                      AppSpacing.xl,
                    ),
                    children: <Widget>[
                      NoticeBox(
                        icon: Icons.info_outline,
                        tone: NoticeTone.neutral,
                        message: l10n.blockBody,
                      ),
                      for (final BlockedPerson person in people)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.md),
                          child: AppCard(
                            child: Row(
                              children: <Widget>[
                                AppAvatar(
                                  name: nameOrFormer(l10n, person.name),
                                  size: 42,
                                  isRound: true,
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Text(
                                    nameOrFormer(l10n, person.name),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                ),
                                UnblockButton(personId: person.uid),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
    );
  }
}
