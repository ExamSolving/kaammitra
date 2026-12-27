import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/select_field.dart';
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
      body: PageBody(
        bottom: AppButton(
          label: l10n.supportSend,
          isLoading: _isBusy,
          onPressed: () => unawaited(_send()),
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
                children: <Widget>[
                  AppSelectField<SupportCategory>(
                    label: l10n.supportCategory,
                    hint: l10n.supportCategoryHint,
                    icon: Icons.category_outlined,
                    value: _category,
                    error: categoryError,
                    options: <SheetOption<SupportCategory>>[
                      for (final SupportCategory category
                          in SupportCategory.values)
                        SheetOption<SupportCategory>(
                          value: category,
                          label: categoryText(l10n, category),
                          icon: switch (category) {
                            SupportCategory.account => Icons.person_outline,
                            SupportCategory.workerProfile =>
                              Icons.badge_outlined,
                            SupportCategory.job => Icons.receipt_long_outlined,
                            SupportCategory.app => Icons.smartphone,
                            SupportCategory.privacy => Icons.lock_outline,
                            SupportCategory.other => Icons.more_horiz,
                          },
                        ),
                    ],
                    onChanged: (SupportCategory category) => setState(() {
                      _category = category;
                      _categoryError = null;
                    }),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppTextField(
                    label: l10n.supportText,
                    helper: l10n.supportTextHelper(SupportRules.daysToAnswer),
                    controller: _text,
                    maxLines: 5,
                    maxLength: SupportRules.maxText,
                    error: _textError,
                  ),
                ],
              ),
              if (error != null) FieldError(error),
            ],
          ),
        ),
      ),
    );
  }
}
