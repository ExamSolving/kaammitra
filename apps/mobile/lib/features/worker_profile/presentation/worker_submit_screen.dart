import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/auth/presentation/consent_tiles.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/section_form.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/section_list.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/worker_summary.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The last step: look at everything once more, agree and send.
class WorkerSubmitScreen extends ConsumerStatefulWidget {
  const WorkerSubmitScreen({
    required this.onOpenSection,
    required this.onDone,
    required this.onBack,
    super.key,
  });

  final ValueChanged<WorkerSection> onOpenSection;
  final VoidCallback onDone;
  final VoidCallback onBack;

  @override
  ConsumerState<WorkerSubmitScreen> createState() => _WorkerSubmitScreenState();
}

class _WorkerSubmitScreenState extends ConsumerState<WorkerSubmitScreen> {
  bool _agrees = false;
  bool _showErrors = false;

  Future<bool?> _submit(WorkerProfile profile) async {
    if (!_agrees || nextRegistrationStep(profile) != null) {
      setState(() => _showErrors = true);
      return null;
    }
    await ref
        .read(workerRepositoryProvider)
        .submit(languageCode: Localizations.localeOf(context).languageCode);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: BrandAppBar(
        title: l10n.workerSubmitTitle,
        actions: <Widget>[ModePill(label: l10n.workerModeLabel)],
        onBack: widget.onBack,
      ),
      body: Column(
        children: <Widget>[
          StepBar(
            step: registrationSteps.length + 1,
            steps: registrationSteps.length + 1,
            label: l10n.workerStep(
              registrationSteps.length + 1,
              registrationSteps.length + 1,
            ),
          ),
          Expanded(
            child: ref
                .watch(ownWorkerProvider)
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
                  data: (WorkerProfile? profile) => profile == null
                      ? MessageView(
                          icon: Icons.assignment_outlined,
                          message: l10n.workerIntroBody,
                          actionLabel: l10n.actionBack,
                          onAction: widget.onBack,
                        )
                      : _content(l10n, profile),
                ),
          ),
        ],
      ),
    );
  }

  Widget _content(AppLocalizations l10n, WorkerProfile profile) {
    final bool isComplete = nextRegistrationStep(profile) == null;
    return SectionForm(
      saveLabel: l10n.workerSubmit,
      onSave: () => _submit(profile),
      onSaved: (_) => widget.onDone(),
      builder: (BuildContext context, {required bool isEnabled}) => <Widget>[
        SectionHeader(l10n.workerSubmitCheck, note: l10n.workerSubmitNote),
        WorkerSummary(profile: profile),
        const SizedBox(height: AppSpacing.md),
        SectionList(
          profile: profile,
          sections: registrationSteps,
          onOpen: widget.onOpenSection,
        ),
        if (_showErrors && !isComplete) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          FieldError(l10n.workerSubmitMissing),
        ],
        const SizedBox(height: AppSpacing.md),
        NoticeBox(icon: Icons.phone_outlined, message: l10n.workerSubmitPhone),
        ConsentTile(
          label: l10n.workerSubmitAgree,
          isChecked: _agrees,
          onChanged: isEnabled
              ? (bool value) => setState(() => _agrees = value)
              : null,
        ),
        if (_showErrors && !_agrees) FieldError(l10n.workerSubmitAgreeError),
      ],
    );
  }
}
