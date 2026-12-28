import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/legal/application/legal_providers.dart';
import 'package:kaammitra_mobile/features/legal/domain/entities/legal_notice.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class LegalScreen extends ConsumerWidget {
  const LegalScreen({required this.noticeId, required this.onBack, super.key});

  /// `privacy` or `terms`.
  final String noticeId;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final String language = Localizations.localeOf(context).languageCode;

    return Scaffold(
      appBar: BrandAppBar(
        title: noticeId == 'terms' ? l10n.legalTerms : l10n.legalPrivacy,
        onBack: onBack,
      ),
      body: ref
          .watch(legalNoticeProvider(noticeId))
          .when(
            loading: () => const SizedBox.shrink(),
            error: (Object error, StackTrace stack) => MessageView(
              icon: Icons.description_outlined,
              message: failureMessage(l10n, error),
            ),
            data: (LegalNotice notice) => PageScroll(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.xs,
                AppSpacing.screen,
                AppSpacing.xl,
              ),
              children: <Widget>[
                for (final LegalSection section in notice.sections)
                  FormSection(
                    title: section.title.resolve(language),
                    children: <Widget>[
                      Text(
                        section.body.resolve(language),
                        style: text.bodyLarge?.copyWith(
                          color: context.palette.inkMuted,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
    );
  }
}
