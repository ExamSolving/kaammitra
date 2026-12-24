import 'dart:async';

import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The frame of every profile form: fields, one button, progress and errors.
class SectionForm extends StatefulWidget {
  const SectionForm({
    required this.saveLabel,
    required this.onSave,
    required this.onSaved,
    required this.builder,
    super.key,
  });

  final String saveLabel;

  /// Gives null when something is not filled in, and otherwise whether the
  /// change waits for staff.
  final Future<bool?> Function() onSave;
  final ValueChanged<bool> onSaved;

  /// Builds the fields. They are off while saving.
  final List<Widget> Function(BuildContext context, {required bool isEnabled})
  builder;

  @override
  State<SectionForm> createState() => _SectionFormState();
}

class _SectionFormState extends State<SectionForm> {
  bool _isBusy = false;
  Object? _failure;

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _isBusy = true;
      _failure = null;
    });
    bool? isPending;
    Object? failure;
    try {
      isPending = await widget.onSave();
    } on Object catch (error) {
      failure = error;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _isBusy = false;
      _failure = failure;
    });
    if (isPending != null) {
      widget.onSaved(isPending);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Object? failure = _failure;
    // A column keeps every field alive, so scrolling never loses text.
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ...widget.builder(context, isEnabled: !_isBusy),
          if (failure != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.lg),
              child: FieldError(
                failureMessage(AppLocalizations.of(context), failure),
              ),
            ),
          const SizedBox(height: AppSpacing.xl),
          AppButton(
            label: widget.saveLabel,
            isLoading: _isBusy,
            onPressed: () => unawaited(_save()),
          ),
        ],
      ),
    );
  }
}

/// A message below something that is not a text field.
class FieldError extends StatelessWidget {
  const FieldError(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      message,
      style: Theme.of(
        context,
      ).textTheme.bodyMedium?.copyWith(color: AppColors.error),
    ),
  );
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.label, {this.note, super.key});

  final String label;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String? note = this.note;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: text.titleMedium),
          if (note != null)
            Text(
              note,
              style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
            ),
        ],
      ),
    );
  }
}
