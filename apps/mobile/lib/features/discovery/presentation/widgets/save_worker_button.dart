import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/utils/save_status.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/discovery/application/discovery_providers.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_details.dart';
import 'package:kaammitra_mobile/features/discovery/domain/repositories/saved_worker_repository.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class SaveWorkerButton extends ConsumerWidget {
  const SaveWorkerButton({
    required this.worker,
    required this.onSignIn,
    super.key,
  });

  final ListedWorker worker;
  final VoidCallback onSignIn;

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref, {
    required bool isSaved,
  }) async {
    final String? uid = ref.read(currentProfileProvider)?.uid;
    if (uid == null) {
      onSignIn();
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final SavedWorkerRepository repository = ref.read(
      savedWorkerRepositoryProvider,
    );
    String message;
    try {
      final SaveStatus status = isSaved
          ? await repository.remove(uid, worker.id)
          : await repository.add(uid, worker);
      message = switch (status) {
        SaveStatus.waiting => l10n.saveWaiting,
        SaveStatus.saved => isSaved ? l10n.savedRemoved : l10n.savedAdded,
      };
    } on Object catch (error) {
      message = failureMessage(l10n, error);
    }
    if (context.mounted) {
      showNotice(context, message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isSaved =
        ref
            .watch(savedWorkersProvider)
            .value
            ?.any((SavedWorker saved) => saved.workerId == worker.id) ??
        false;
    return IconButton(
      icon: Icon(isSaved ? Icons.bookmark : Icons.bookmark_border),
      color: Theme.of(context).colorScheme.primary,
      tooltip: isSaved ? l10n.savedRemove : l10n.savedAdd,
      onPressed: () => unawaited(_toggle(context, ref, isSaved: isSaved)),
    );
  }
}
