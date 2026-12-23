import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/choice_card.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// First launch: language and mode. No login is asked for here.
class StartScreen extends ConsumerStatefulWidget {
  const StartScreen({super.key});

  @override
  ConsumerState<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends ConsumerState<StartScreen> {
  AppMode _mode = AppMode.customer;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final String language = Localizations.localeOf(context).languageCode;
    final AppPreferencesController controller = ref.read(
      appPreferencesProvider.notifier,
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: <Widget>[
            const SizedBox(height: AppSpacing.xxl),
            Text(l10n.appName, style: text.headlineMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.tagline,
              style: text.bodyLarge?.copyWith(color: AppColors.inkMuted),
            ),
            const SizedBox(height: AppSpacing.xxl),
            Text(l10n.startLanguageTitle, style: text.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            // Each language is always written in its own script.
            ChoiceCard(
              title: 'हिन्दी',
              isSelected: language == 'hi',
              onTap: () => controller.setLanguage('hi'),
            ),
            const SizedBox(height: AppSpacing.sm),
            ChoiceCard(
              title: 'English',
              isSelected: language == 'en',
              onTap: () => controller.setLanguage('en'),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(l10n.startModeTitle, style: text.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            ChoiceCard(
              icon: Icons.search,
              title: l10n.modeCustomerTitle,
              body: l10n.modeCustomerBody,
              isSelected: _mode == AppMode.customer,
              onTap: () => setState(() => _mode = AppMode.customer),
            ),
            const SizedBox(height: AppSpacing.sm),
            ChoiceCard(
              icon: Icons.handyman_outlined,
              title: l10n.modeWorkerTitle,
              body: l10n.modeWorkerBody,
              isSelected: _mode == AppMode.worker,
              onTap: () => setState(() => _mode = AppMode.worker),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(AppSpacing.screen),
        child: AppButton(
          label: l10n.actionContinue,
          onPressed: () => controller.completeStart(_mode),
        ),
      ),
    );
  }
}
