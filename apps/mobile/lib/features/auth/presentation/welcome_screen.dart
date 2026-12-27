import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/person_name.dart';
import 'package:kaammitra_mobile/features/auth/presentation/consent_tiles.dart';
import 'package:kaammitra_mobile/features/catalogue/presentation/area_bar.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// After the first login: name, place, age and consent. The place is optional.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({
    required this.activeMode,
    required this.onOpenNotice,
    required this.onChooseArea,
    super.key,
  });

  /// `customer` or `worker`, as chosen on the first screen.
  final String activeMode;
  final ValueChanged<String> onOpenNotice;
  final VoidCallback onChooseArea;

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final TextEditingController _name = TextEditingController();
  bool _isAdult = false;
  bool _agrees = false;
  bool _isBusy = false;
  bool _showErrors = false;
  Object? _failure;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _isNameValid => isPersonName(_name.text);

  Future<void> _submit() async {
    if (!_isNameValid || !_isAdult || !_agrees) {
      setState(() => _showErrors = true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _isBusy = true;
      _failure = null;
    });
    final AppConfig config = ref.read(appConfigProvider);
    try {
      // When the new profile arrives, the router leaves this screen.
      await ref
          .read(profileRepositoryProvider)
          .create(
            displayName: _name.text.trim(),
            languageCode: Localizations.localeOf(context).languageCode,
            activeMode: widget.activeMode,
            privacyVersion: config.privacyVersion,
            termsVersion: config.termsVersion,
          );
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _failure = error;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final Object? failure = _failure;

    return Scaffold(
      appBar: const BrandAppBar(),
      body: PageBody(
        bottom: AppButton(
          label: l10n.actionContinue,
          isLoading: _isBusy,
          onPressed: () => unawaited(_submit()),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.sm,
            AppSpacing.screen,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(l10n.welcomeTitle, style: text.headlineMedium),
              const SizedBox(height: AppSpacing.screen),
              FormSection(
                children: <Widget>[
                  AppTextField(
                    key: const ValueKey<String>('name'),
                    label: l10n.welcomeNameLabel,
                    controller: _name,
                    helper: l10n.welcomeNameHelper,
                    error: _showErrors && !_isNameValid
                        ? l10n.welcomeNameError
                        : null,
                    isEnabled: !_isBusy,
                    keyboardType: TextInputType.name,
                    autofillHints: const <String>[AutofillHints.name],
                    inputFormatters: <TextInputFormatter>[
                      LengthLimitingTextInputFormatter(60),
                    ],
                    onChanged: (_) {
                      if (_showErrors) {
                        setState(() {});
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AreaBar(onTap: widget.onChooseArea),
                ],
              ),
              NoticeBox(
                icon: Icons.lock_outline,
                message: l10n.welcomePrivacySummary,
              ),
              const SizedBox(height: AppSpacing.md),
              NoticeLinks(onOpenNotice: widget.onOpenNotice),
              const SizedBox(height: AppSpacing.md),
              FormSection(
                children: <Widget>[
                  ConsentTile(
                    label: l10n.welcomeAdult,
                    isChecked: _isAdult,
                    onChanged: _isBusy
                        ? null
                        : (bool value) => setState(() => _isAdult = value),
                  ),
                  ConsentTile(
                    label: l10n.welcomeAgree,
                    isChecked: _agrees,
                    onChanged: _isBusy
                        ? null
                        : (bool value) => setState(() => _agrees = value),
                  ),
                  if (_showErrors && !(_isAdult && _agrees))
                    FieldError(l10n.welcomeConsentError),
                ],
              ),
              if (failure != null) FieldError(failureMessage(l10n, failure)),
              AppButton(
                label: l10n.accountSignOut,
                kind: AppButtonKind.text,
                onPressed: _isBusy
                    ? null
                    : () => unawaited(ref.read(signOutProvider)()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
