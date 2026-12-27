import 'package:flutter/services.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/choice_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/utils/money.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/indian_phone.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry_draft.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/job_texts.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/when_picker.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The amount that was agreed, or none.
typedef FinalAmount = ({int? paise});
typedef Dispute = ({DisputeReason reason, String note});
typedef NewTime = ({DateTime day, TimeSlot slot});

/// Each of these gives null when it is closed without an answer.
Future<FinalAmount?> askFinalAmount(BuildContext context) =>
    _show<FinalAmount>(context, const _AmountSheet());

Future<Dispute?> askDispute(BuildContext context) =>
    _show<Dispute>(context, const _DisputeSheet());

Future<NewTime?> askNewTime(BuildContext context) =>
    _show<NewTime>(context, const _TimeSheet());

Future<T?> _show<T>(BuildContext context, Widget sheet) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext context) => sheet,
    );

/// Title, fields and one button, always above the keyboard.
class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.title,
    required this.actionLabel,
    required this.onAction,
    required this.children,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      AppSpacing.screen,
      0,
      AppSpacing.screen,
      AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: AppSpacing.lg),
        ...children,
        const SizedBox(height: AppSpacing.lg),
        AppButton(label: actionLabel, onPressed: onAction),
      ],
    ),
  );
}

class _AmountSheet extends StatefulWidget {
  const _AmountSheet();

  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  final TextEditingController _rupees = TextEditingController();
  bool _isWrong = false;

  @override
  void dispose() {
    _rupees.dispose();
    super.dispose();
  }

  void _finish() {
    final String text = IndianPhone.toLatinDigits(_rupees.text);
    final int? rupees = int.tryParse(text);
    if (text.isEmpty) {
      Navigator.of(context).pop<FinalAmount>((paise: null));
    } else if (rupees == null ||
        rupees == 0 ||
        rupees * 100 > Booking.maxAmountPaise) {
      setState(() => _isWrong = true);
    } else {
      Navigator.of(context).pop<FinalAmount>((paise: rupees * 100));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return _Sheet(
      title: l10n.jobFinishTitle,
      actionLabel: l10n.jobFinish,
      onAction: _finish,
      children: <Widget>[
        AppTextField(
          label: l10n.jobAmount,
          helper: l10n.jobAmountHelper,
          controller: _rupees,
          prefixText: '₹ ',
          keyboardType: TextInputType.number,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.allow(RegExp('[0-9०-९]')),
          ],
          error: _isWrong
              ? l10n.jobAmountError(formatPaise(Booking.maxAmountPaise))
              : null,
        ),
      ],
    );
  }
}

class _DisputeSheet extends StatefulWidget {
  const _DisputeSheet();

  @override
  State<_DisputeSheet> createState() => _DisputeSheetState();
}

class _DisputeSheetState extends State<_DisputeSheet> {
  static const int _maxNote = 500;

  final TextEditingController _note = TextEditingController();
  DisputeReason? _reason;
  bool _showErrors = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _send() {
    final DisputeReason? reason = _reason;
    if (reason == null) {
      setState(() => _showErrors = true);
      return;
    }
    Navigator.of(context).pop<Dispute>((reason: reason, note: _note.text));
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return _Sheet(
      title: l10n.jobDisputeTitle,
      actionLabel: l10n.jobDisputeSend,
      onAction: _send,
      children: <Widget>[
        for (final DisputeReason item in DisputeReason.values)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: ChoiceCard(
              title: disputeText(l10n, item),
              isSelected: item == _reason,
              onTap: () => setState(() => _reason = item),
            ),
          ),
        if (_showErrors && _reason == null)
          FieldError(l10n.workerServicesError),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: l10n.jobDisputeNote,
          helper: l10n.jobDisputeNoteHelper,
          controller: _note,
          maxLines: 3,
          maxLength: _maxNote,
        ),
      ],
    );
  }
}

class _TimeSheet extends StatefulWidget {
  const _TimeSheet();

  @override
  State<_TimeSheet> createState() => _TimeSheetState();
}

class _TimeSheetState extends State<_TimeSheet> {
  late NewTime _time = firstPossibleTime(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return _Sheet(
      title: l10n.jobNewTime,
      actionLabel: l10n.jobNewTimeSend,
      onAction: () => Navigator.of(context).pop<NewTime>(_time),
      children: <Widget>[
        WhenPicker(
          day: _time.day,
          slot: _time.slot,
          onChanged: (DateTime day, TimeSlot slot) =>
              setState(() => _time = (day: day, slot: slot)),
        ),
        const SizedBox(height: AppSpacing.sm),
        NoticeBox(
          icon: Icons.info_outline,
          tone: NoticeTone.neutral,
          message: l10n.jobNewTimeNote,
        ),
      ],
    );
  }
}
