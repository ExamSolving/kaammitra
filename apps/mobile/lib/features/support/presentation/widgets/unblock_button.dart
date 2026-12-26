import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/support/application/support_providers.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class UnblockButton extends ConsumerStatefulWidget {
  const UnblockButton({required this.personId, super.key});

  final String personId;

  @override
  ConsumerState<UnblockButton> createState() => _UnblockButtonState();
}

class _UnblockButtonState extends ConsumerState<UnblockButton> {
  bool _isBusy = false;

  Future<void> _unblock() async {
    setState(() => _isBusy = true);
    try {
      await ref
          .read(supportRepositoryProvider)
          .setBlocked(widget.personId, isBlocked: false);
    } on Object catch (error) {
      if (mounted) {
        showNotice(
          context,
          failureMessage(AppLocalizations.of(context), error),
        );
      }
    }
    if (mounted) {
      setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppButton(
    label: AppLocalizations.of(context).unblock,
    kind: AppButtonKind.text,
    isExpanded: false,
    isLoading: _isBusy,
    onPressed: () => unawaited(_unblock()),
  );
}
