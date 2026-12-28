import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/presentation/consent_tiles.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Shown when the privacy notice or terms have a new version.
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({required this.onOpenNotice, super.key});

  final ValueChanged<String> onOpenNotice;

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  bool _isBusy = false;

  Future<void> _accept() async {
    setState(() => _isBusy = true);
    final AppConfig config = ref.read(appConfigProvider);
    try {
      await ref
          .read(profileRepositoryProvider)
          .acceptNotices(
            languageCode: Localizations.localeOf(context).languageCode,
            privacyVersion: config.privacyVersion,
            termsVersion: config.termsVersion,
          );
    } on Object catch (error) {
      if (mounted) {
        setState(() => _isBusy = false);
        showNotice(
          context,
          failureMessage(AppLocalizations.of(context), error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: const BrandAppBar(),
      body: PageBody(
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AppButton(
              label: l10n.consentAccept,
              isLoading: _isBusy,
              onPressed: () => unawaited(_accept()),
            ),
            AppButton(
              label: l10n.accountSignOut,
              kind: AppButtonKind.text,
              onPressed: _isBusy
                  ? null
                  : () => unawaited(ref.read(signOutProvider)()),
            ),
          ],
        ),
        child: PageScroll(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: <Widget>[
            Text(l10n.consentTitle, style: text.headlineMedium),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.consentBody,
              style: text.bodyLarge?.copyWith(color: context.palette.inkMuted),
            ),
            const SizedBox(height: AppSpacing.xl),
            NoticeLinks(onOpenNotice: widget.onOpenNotice),
          ],
        ),
      ),
    );
  }
}
