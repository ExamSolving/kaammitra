import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/utils/save_status.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/person_name.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/customer_profile/presentation/save_notice.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class EditNameScreen extends ConsumerStatefulWidget {
  const EditNameScreen({required this.onDone, super.key});

  final VoidCallback onDone;

  @override
  ConsumerState<EditNameScreen> createState() => _EditNameScreenState();
}

class _EditNameScreenState extends ConsumerState<EditNameScreen> {
  late final TextEditingController _name = TextEditingController(
    text: ref.read(currentProfileProvider)?.displayName,
  );
  bool _isBusy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final UserProfile? profile = ref.read(currentProfileProvider);
    if (profile == null) {
      return;
    }
    if (!isPersonName(_name.text)) {
      setState(() => _error = l10n.welcomeNameError);
      return;
    }
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      final SaveStatus status = await ref
          .read(profileRepositoryProvider)
          .updateDetails(profile.uid, displayName: _name.text.trim());
      if (mounted) {
        showSaveNotice(context, status);
        widget.onDone();
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _error = failureMessage(l10n, error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: BrandAppBar(title: l10n.profileEditName, onBack: widget.onDone),
      body: PageBody(
        bottom: AppButton(
          label: l10n.actionSave,
          isLoading: _isBusy,
          onPressed: () => unawaited(_save()),
        ),
        child: PageScroll(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          children: <Widget>[
            FormSection(
              children: <Widget>[
                AppTextField(
                  label: l10n.welcomeNameLabel,
                  controller: _name,
                  helper: l10n.welcomeNameHelper,
                  error: _error,
                  isEnabled: !_isBusy,
                  keyboardType: TextInputType.name,
                  inputFormatters: <TextInputFormatter>[
                    LengthLimitingTextInputFormatter(60),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
