import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/prepared_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/forms/area_form.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/forms/basics_form.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/forms/hours_form.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/forms/photos_form.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/forms/services_form.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/forms/work_form.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/prepared_card.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/worker_labels.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// One part of the profile. During registration it shows the progress and
/// leads to the next step; later it is an edit screen.
class WorkerSectionScreen extends ConsumerWidget {
  const WorkerSectionScreen({
    required this.section,
    required this.isRegistration,
    required this.onChooseArea,
    required this.onDone,
    required this.onBack,
    super.key,
  });

  final WorkerSection section;
  final bool isRegistration;
  final ChooseArea onChooseArea;

  /// After saving.
  final VoidCallback onDone;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int step = registrationSteps.indexOf(section) + 1;

    return Scaffold(
      appBar: BrandAppBar(
        title: section.title(l10n),
        actions: <Widget>[ModePill(label: l10n.workerModeLabel)],
        onBack: onBack,
      ),
      body: Column(
        children: <Widget>[
          if (isRegistration)
            _Progress(step: step, steps: registrationSteps.length + 1),
          Expanded(
            child: ref
                .watch(ownWorkerProvider)
                .when(
                  skipLoadingOnReload: true,
                  loading: _loading,
                  error: (Object error, StackTrace stack) => MessageView(
                    icon: Icons.cloud_off_outlined,
                    message: failureMessage(l10n, error),
                    actionLabel: l10n.actionRetry,
                    onAction: () => ref.invalidate(ownWorkerProvider),
                  ),
                  data: (WorkerProfile? profile) =>
                      _form(context, ref, profile),
                ),
          ),
        ],
      ),
    );
  }

  static Widget _loading() => const Padding(
    padding: EdgeInsets.all(AppSpacing.screen),
    child: SkeletonGroup(child: Skeleton(height: 200)),
  );

  Widget _form(BuildContext context, WidgetRef ref, WorkerProfile? profile) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String label = isRegistration ? l10n.actionContinue : l10n.actionSave;
    final bool isLocked = profile?.verification == Verification.submitted;

    void saved(bool isPending) {
      if (!isRegistration) {
        showNotice(context, isPending ? l10n.workerPending : l10n.saveDone);
      }
      onDone();
    }

    if (section == WorkerSection.basics) {
      return _BasicsLoader(
        profile: profile,
        isLocked: isLocked,
        saveLabel: label,
        onSaved: saved,
      );
    }
    if (profile == null) {
      // An old link: the name comes first.
      return MessageView(
        icon: Icons.assignment_outlined,
        message: l10n.workerIntroBody,
        actionLabel: l10n.actionBack,
        onAction: onBack,
      );
    }
    return switch (section) {
      WorkerSection.basics || WorkerSection.services => ServicesForm(
        initial: profile.serviceIds,
        isLocked: isLocked,
        saveLabel: label,
        onSaved: saved,
      ),
      WorkerSection.work => WorkForm(
        profile: profile,
        saveLabel: label,
        onSaved: saved,
      ),
      WorkerSection.area => AreaForm(
        profile: profile,
        onChooseArea: onChooseArea,
        saveLabel: label,
        onSaved: saved,
      ),
      WorkerSection.photos => PhotosForm(
        profile: profile,
        isLocked: isLocked,
        doneLabel: isRegistration ? l10n.actionContinue : l10n.actionDone,
        onDone: onDone,
      ),
      WorkerSection.hours => HoursForm(
        initial: profile.workingHours,
        saveLabel: label,
        onSaved: saved,
      ),
    };
  }
}

/// The WhatsApp number is private, so it is loaded only for this form.
class _BasicsLoader extends ConsumerStatefulWidget {
  const _BasicsLoader({
    required this.profile,
    required this.isLocked,
    required this.saveLabel,
    required this.onSaved,
  });

  final WorkerProfile? profile;
  final bool isLocked;
  final String saveLabel;
  final ValueChanged<bool> onSaved;

  @override
  ConsumerState<_BasicsLoader> createState() => _BasicsLoaderState();
}

class _BasicsLoaderState extends ConsumerState<_BasicsLoader> {
  /// Saving creates the profile. The form must survive that moment, or the
  /// next step would never open.
  late final bool _isNew = widget.profile == null;

  /// Taken over from staff: the form then starts with the saved values.
  bool _wasPrepared = false;

  @override
  Widget build(BuildContext context) {
    final WorkerProfile? profile = widget.profile;
    if (_isNew && !_wasPrepared) {
      final AsyncValue<PreparedProfile?> state = ref.watch(
        preparedProfileProvider,
      );
      final PreparedProfile? prepared = state.value;
      if (prepared != null) {
        _wasPrepared = true;
        return PreparedCard(prepared: prepared);
      }
      if (state.isLoading && !state.hasError) {
        return WorkerSectionScreen._loading();
      }
      return BasicsForm(
        key: const ValueKey<String>('basics'),
        initialName: ref.read(currentProfileProvider)?.displayName ?? '',
        initialLanguages: const <SpokenLanguage>[SpokenLanguage.hi],
        // Most workers use WhatsApp on the number they signed in with.
        initialWhatsapp: ref.read(authUserProvider).value?.phone ?? '',
        isNameLocked: false,
        saveLabel: widget.saveLabel,
        onSaved: widget.onSaved,
      );
    }
    if (profile == null) {
      final PreparedProfile? prepared = ref
          .watch(preparedProfileProvider)
          .value;
      return prepared == null
          ? WorkerSectionScreen._loading()
          : PreparedCard(prepared: prepared);
    }
    return ref
        .watch(ownWhatsappProvider(profile.uid))
        .when(
          loading: WorkerSectionScreen._loading,
          error: (Object error, StackTrace stack) => MessageView(
            icon: Icons.cloud_off_outlined,
            message: failureMessage(AppLocalizations.of(context), error),
            actionLabel: AppLocalizations.of(context).actionRetry,
            onAction: () => ref.invalidate(ownWhatsappProvider(profile.uid)),
          ),
          data: (String? whatsapp) => BasicsForm(
            key: const ValueKey<String>('basics'),
            initialName: profile.displayName,
            initialLanguages: profile.languages,
            initialWhatsapp: whatsapp ?? '',
            isNameLocked: widget.isLocked,
            saveLabel: widget.saveLabel,
            onSaved: widget.onSaved,
          ),
        );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.step, required this.steps});

  final int step;
  final int steps;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            AppLocalizations.of(context).workerStep(step, steps),
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          ExcludeSemantics(
            child: LinearProgressIndicator(value: step / steps, minHeight: 6),
          ),
        ],
      ),
    );
  }
}
