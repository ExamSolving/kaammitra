import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/features/support/application/support_providers.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/support_ticket.dart';
import 'package:kaammitra_mobile/features/support/presentation/support_texts.dart';
import 'package:kaammitra_mobile/features/support/presentation/widgets/request_ids.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// A new question to the team.
class AskScreen extends ConsumerStatefulWidget {
  const AskScreen({required this.onSent, required this.onBack, super.key});

  /// Opens the new question.
  final ValueChanged<String> onSent;
  final VoidCallback onBack;

  @override
  ConsumerState<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends ConsumerState<AskScreen> {
  final TextEditingController _text = TextEditingController();
  final RequestIds _requests = RequestIds();
  SupportCategory? _category;
  bool _isBusy = false;
  String? _categoryError;
  String? _textError;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final SupportCategory? category = _category;
    final String text = _text.text.trim();
    final bool isShort = text.length < SupportRules.minText;
    setState(() {
      _categoryError = category == null ? l10n.chooseOne : null;
      _textError = isShort ? l10n.supportTextMissing : null;
      _error = null;
      _isBusy = category != null && !isShort;
    });
    if (category == null || isShort) {
      return;
    }
    try {
      final String id = await ref
          .read(supportRepositoryProvider)
          .ask(
            category,
            text,
            requestId: _requests.forContent('${category.code} $text'),
          );
      if (mounted) {
        widget.onSent(id);
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _error = supportFailureMessage(l10n, error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? categoryError = _categoryError;
    final String? error = _error;
    return Scaffold(
      appBar: BrandAppBar(title: l10n.supportAsk, onBack: widget.onBack),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SectionLabel(l10n.supportCategory),
            Wrap(
              spacing: AppSpacing.sm,
              children: <Widget>[
                for (final SupportCategory category in SupportCategory.values)
                  ChoiceChip(
                    label: Text(categoryText(l10n, category)),
                    selected: _category == category,
                    onSelected: (_) => setState(() {
                      _category = category;
                      _categoryError = null;
                    }),
                  ),
              ],
            ),
            if (categoryError != null) FieldError(categoryError),
            const SizedBox(height: AppSpacing.xl),
            AppTextField(
              label: l10n.supportText,
              helper: l10n.supportTextHelper(SupportRules.daysToAnswer),
              controller: _text,
              maxLines: 5,
              maxLength: SupportRules.maxText,
              error: _textError,
            ),
            const SizedBox(height: AppSpacing.lg),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: FieldError(error),
              ),
            AppButton(
              label: l10n.supportSend,
              isLoading: _isBusy,
              onPressed: () => unawaited(_send()),
            ),
          ],
        ),
      ),
    );
  }
}
