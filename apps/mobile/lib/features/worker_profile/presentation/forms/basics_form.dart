import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/indian_phone.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/person_name.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/section_form.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/worker_labels.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Name, languages and WhatsApp.
class BasicsForm extends ConsumerStatefulWidget {
  const BasicsForm({
    required this.initialName,
    required this.initialLanguages,
    required this.initialWhatsapp,
    required this.isNameLocked,
    required this.saveLabel,
    required this.onSaved,
    super.key,
  });

  final String initialName;
  final List<SpokenLanguage> initialLanguages;

  /// Empty when the worker does not use WhatsApp.
  final String initialWhatsapp;

  /// While staff check the profile.
  final bool isNameLocked;
  final String saveLabel;
  final ValueChanged<bool> onSaved;

  @override
  ConsumerState<BasicsForm> createState() => _BasicsFormState();
}

class _BasicsFormState extends ConsumerState<BasicsForm> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initialName,
  );
  late final TextEditingController _whatsapp = TextEditingController(
    text: widget.initialWhatsapp.replaceFirst('+91', ''),
  );
  late final Set<SpokenLanguage> _languages = widget.initialLanguages.toSet();
  bool _showErrors = false;

  bool get _isNameValid => isPersonName(_name.text);
  bool get _isWhatsappValid =>
      _whatsapp.text.trim().isEmpty ||
      IndianPhone.tryParse(_whatsapp.text) != null;

  @override
  void dispose() {
    _name.dispose();
    _whatsapp.dispose();
    super.dispose();
  }

  Future<bool?> _save() async {
    if (!_isNameValid || !_isWhatsappValid || _languages.isEmpty) {
      setState(() => _showErrors = true);
      return null;
    }
    return ref
        .read(workerRepositoryProvider)
        .saveBasics(
          displayName: _name.text.trim(),
          languages: SpokenLanguage.values.where(_languages.contains).toList(),
          whatsappPhone: IndianPhone.tryParse(_whatsapp.text)?.e164,
        );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return SectionForm(
      saveLabel: widget.saveLabel,
      onSave: _save,
      onSaved: widget.onSaved,
      builder: (BuildContext context, {required bool isEnabled}) => <Widget>[
        FormSection(
          children: <Widget>[
            AppTextField(
              key: const ValueKey<String>('worker_name'),
              label: l10n.workerName,
              controller: _name,
              helper: widget.isNameLocked
                  ? l10n.workerLocked
                  : l10n.workerNameHelper,
              error: _showErrors && !_isNameValid
                  ? l10n.welcomeNameError
                  : null,
              isEnabled: isEnabled && !widget.isNameLocked,
              keyboardType: TextInputType.name,
              inputFormatters: <TextInputFormatter>[
                LengthLimitingTextInputFormatter(60),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            SectionLabel(l10n.workerLanguages),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final SpokenLanguage language in SpokenLanguage.values)
                  FilterChip(
                    label: Text(language.label),
                    selected: _languages.contains(language),
                    onSelected: isEnabled
                        ? (bool isChosen) => setState(
                            () => isChosen
                                ? _languages.add(language)
                                : _languages.remove(language),
                          )
                        : null,
                  ),
              ],
            ),
            if (_showErrors && _languages.isEmpty)
              FieldError(l10n.workerLanguagesError),
            const SizedBox(height: AppSpacing.xl),
            AppTextField(
              key: const ValueKey<String>('worker_whatsapp'),
              label: l10n.workerWhatsapp,
              controller: _whatsapp,
              prefixText: '+91 ',
              helper: l10n.workerWhatsappHelper,
              error: _showErrors && !_isWhatsappValid ? l10n.errorPhone : null,
              isEnabled: isEnabled,
              keyboardType: TextInputType.phone,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp('[0-9०-९+ -]')),
                LengthLimitingTextInputFormatter(16),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
