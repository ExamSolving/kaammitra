import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/choice_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/enquiry_photos.dart';
import 'package:kaammitra_mobile/features/support/application/support_providers.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/report.dart';
import 'package:kaammitra_mobile/features/support/presentation/support_texts.dart';
import 'package:kaammitra_mobile/features/support/presentation/widgets/request_ids.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Tells the team about a person, a job or a review.
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({
    required this.target,
    required this.targetId,
    required this.onSignIn,
    required this.onDone,
    this.personId,
    super.key,
  });

  final ReportTarget target;
  final String targetId;

  /// Who can be blocked. Null for a review.
  final String? personId;
  final VoidCallback onSignIn;
  final VoidCallback onDone;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  final TextEditingController _details = TextEditingController();
  final List<EnquiryPhoto> _photos = <EnquiryPhoto>[];
  final RequestIds _requests = RequestIds();
  ReportReason? _reason;
  bool _alsoBlock = false;
  bool _isBusy = false;
  String? _reasonError;
  String? _detailsError;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ReportReason? reason = _reason;
    final String details = _details.text.trim();
    final bool needsDetails =
        reason == ReportReason.other &&
        details.length < ReportDraft.minDetailsForOther;
    final bool isWaiting = _photos.any((EnquiryPhoto item) => item.id == null);
    setState(() {
      _reasonError = reason == null ? l10n.chooseOne : null;
      _detailsError = needsDetails ? l10n.reportDetailsMissing : null;
      _error = isWaiting ? l10n.reportPhotosWaiting : null;
    });
    if (reason == null || needsDetails || isWaiting) {
      return;
    }
    final ReportDraft draft = ReportDraft(
      target: widget.target,
      targetId: widget.targetId,
      reason: reason,
      details: details,
      photoIds: <String>[for (final EnquiryPhoto photo in _photos) ?photo.id],
      alsoBlock: _alsoBlock,
    );
    await _run(
      () => ref
          .read(supportRepositoryProvider)
          .report(
            draft,
            requestId: _requests.forContent(
              '${reason.code} $_alsoBlock ${draft.photoIds} $details',
            ),
          ),
      l10n.reportSent,
    );
  }

  Future<void> _blockOnly(String personId) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isSure = await showConfirmDialog(
      context,
      title: l10n.blockTitle,
      body: l10n.blockBody,
      confirmLabel: l10n.blockAction,
    );
    if (isSure && mounted) {
      await _run(
        () => ref
            .read(supportRepositoryProvider)
            .setBlocked(personId, isBlocked: true),
        l10n.blockDone,
      );
    }
  }

  Future<void> _run(Future<void> Function() action, String notice) async {
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) {
        showNotice(context, notice);
        widget.onDone();
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _error = supportFailureMessage(AppLocalizations.of(context), error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isReview = widget.target == ReportTarget.review;
    return Scaffold(
      appBar: BrandAppBar(
        title: isReview ? l10n.reportReviewTitle : l10n.reportTitle,
        onBack: widget.onDone,
      ),
      body: ref.watch(currentProfileProvider) == null
          ? MessageView(
              icon: Icons.flag_outlined,
              message: l10n.reportSignIn,
              actionLabel: l10n.accountSignIn,
              onAction: widget.onSignIn,
            )
          : _form(l10n, isReview: isReview),
    );
  }

  Widget _form(AppLocalizations l10n, {required bool isReview}) {
    final String? reasonError = _reasonError;
    final String? error = _error;
    final String? personId = widget.personId;
    final bool isBlocked = ref.watch(blockedIdsProvider).contains(personId);
    final bool canBlock = personId != null && !isBlocked;
    return PageBody(
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AppButton(
            label: l10n.reportSend,
            isLoading: _isBusy,
            onPressed: () => unawaited(_send()),
          ),
          if (canBlock)
            AppButton(
              label: l10n.blockOnly,
              kind: AppButtonKind.text,
              onPressed: _isBusy ? null : () => unawaited(_blockOnly(personId)),
            ),
        ],
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.xs,
          AppSpacing.screen,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            FormSection(
              title: l10n.reportReason,
              note: l10n.reportPrivate,
              children: <Widget>[
                for (final ReportReason reason in widget.target.reasons)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: ChoiceCard(
                      title: reasonText(l10n, reason),
                      isSelected: _reason == reason,
                      onTap: () => setState(() {
                        _reason = reason;
                        _reasonError = null;
                      }),
                    ),
                  ),
                if (_reason == ReportReason.safety)
                  NoticeBox(
                    icon: Icons.emergency_outlined,
                    tone: NoticeTone.error,
                    message: l10n.reportEmergency,
                  ),
                if (reasonError != null) FieldError(reasonError),
              ],
            ),
            FormSection(
              children: <Widget>[
                AppTextField(
                  label: l10n.reportDetails,
                  helper: l10n.reportDetailsHelper,
                  controller: _details,
                  maxLines: 4,
                  maxLength: ReportDraft.maxDetails,
                  error: _detailsError,
                ),
                if (!isReview) ...<Widget>[
                  const SizedBox(height: AppSpacing.lg),
                  EnquiryPhotos(
                    photos: _photos,
                    note: l10n.reportPhotosNote,
                    onChanged: () => setState(() {}),
                  ),
                ],
              ],
            ),
            if (canBlock)
              FormSection(
                children: <Widget>[
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(l10n.reportAlsoBlock),
                    subtitle: Text(l10n.blockBody),
                    value: _alsoBlock,
                    onChanged: (bool? value) =>
                        setState(() => _alsoBlock = value ?? false),
                  ),
                ],
              ),
            if (error != null) FieldError(error),
          ],
        ),
      ),
    );
  }
}
