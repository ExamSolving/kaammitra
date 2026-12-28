import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_avatar.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/session.dart';
import 'package:kaammitra_mobile/features/discovery/application/discovery_providers.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_details.dart';
import 'package:kaammitra_mobile/features/discovery/presentation/widgets/save_worker_button.dart';
import 'package:kaammitra_mobile/features/discovery/presentation/widgets/worker_card.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The "Saved" tab.
class SavedWorkersScreen extends ConsumerWidget {
  const SavedWorkersScreen({
    required this.onOpenWorker,
    required this.onSignIn,
    super.key,
  });

  final ValueChanged<String> onOpenWorker;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: BrandAppBar(title: l10n.navSaved),
      body: ref.watch(sessionProvider) is GuestSession
          ? MessageView(
              icon: Icons.bookmark_border,
              message: l10n.savedGuest,
              actionLabel: l10n.accountSignIn,
              onAction: onSignIn,
            )
          : ref
                .watch(savedWorkersProvider)
                .when(
                  skipLoadingOnReload: true,
                  loading: () => const Padding(
                    padding: EdgeInsets.all(AppSpacing.screen),
                    child: SkeletonGroup(child: Skeleton(height: 150)),
                  ),
                  error: (Object error, StackTrace stack) => LoadErrorView(
                    message: failureMessage(l10n, error),
                    actionLabel: l10n.actionRetry,
                    onAction: () => ref.invalidate(savedWorkersProvider),
                  ),
                  data: (List<SavedWorker> saved) => saved.isEmpty
                      ? MessageView(
                          icon: Icons.bookmark_border,
                          message: l10n.savedEmpty,
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.screen,
                            AppSpacing.xs,
                            AppSpacing.screen,
                            AppSpacing.xl,
                          ),
                          itemCount: saved.length,
                          separatorBuilder: (BuildContext context, int index) =>
                              const SizedBox(height: AppSpacing.md),
                          itemBuilder: (BuildContext context, int index) =>
                              _SavedRow(
                                key: ValueKey<String>(saved[index].workerId),
                                saved: saved[index],
                                onOpen: onOpenWorker,
                              ),
                        ),
                ),
    );
  }
}

/// Loads the worker again, because prices and availability change.
class _SavedRow extends ConsumerWidget {
  const _SavedRow({required this.saved, required this.onOpen, super.key});

  final SavedWorker saved;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final AsyncValue<ListedWorker?> state = ref.watch(
      workerProvider(saved.workerId),
    );
    final ListedWorker? worker = state.value;
    if (worker != null) {
      return WorkerCard(worker: worker, onTap: () => onOpen(worker.id));
    }
    if (state.isLoading && !state.hasError) {
      return const SkeletonGroup(child: Skeleton(height: 150));
    }
    return AppCard(
      child: Row(
        children: <Widget>[
          AppAvatar(name: saved.name, size: 56),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(saved.name, style: text.titleMedium),
                Text(
                  state.hasError
                      ? failureMessage(l10n, state.error!)
                      : l10n.findWorkerGone,
                  style: text.bodyMedium?.copyWith(
                    color: context.palette.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          SaveWorkerButton(
            worker: ListedWorker(id: saved.workerId, displayName: saved.name),
            onSignIn: () {},
          ),
        ],
      ),
    );
  }
}
