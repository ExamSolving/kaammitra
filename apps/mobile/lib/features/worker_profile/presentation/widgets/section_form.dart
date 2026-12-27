import 'dart:async';

import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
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
    return PageBody(
      bottom: AppButton(
        label: widget.saveLabel,
        isLoading: _isBusy,
        onPressed: () => unawaited(_save()),
      ),
      // A column keeps every field alive, so scrolling never loses text.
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
            ...widget.builder(context, isEnabled: !_isBusy),
            if (failure != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.lg),
                child: FieldError(
                  failureMessage(AppLocalizations.of(context), failure),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
