import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/services/installed_version.dart';
import 'package:kaammitra_mobile/core/services/link_opener.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Offers a newer version. True means that somebody wants it, false "later".
Future<bool?> showUpdateDialog(BuildContext context) => showDialog<bool>(
  context: context,
  // A tap beside the dialog is too easily an accident.
  barrierDismissible: false,
  builder: (BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.all(AppSpacing.xl),
    clipBehavior: Clip.antiAlias,
    child: UpdateCard(
      onUpdate: () => Navigator.of(context).pop(true),
      onLater: () => Navigator.of(context).pop(false),
    ),
  ),
);

/// Opens Google Play, or says how to find the app there.
Future<void> openStore(BuildContext context, LinkOpener links) async {
  if (!await links.store() && context.mounted) {
    showNotice(context, AppLocalizations.of(context).updateStoreError);
  }
}

/// Replaces the whole app when the installed version may not be used any more.
class UpdateRequiredScreen extends ConsumerWidget {
  const UpdateRequiredScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SafeArea(
      minimum: const EdgeInsets.all(AppSpacing.xl),
      child: Center(
        child: Material(
          color: context.palette.sheet,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sheet),
            side: BorderSide(color: context.palette.border),
          ),
          child: UpdateCard(
            onUpdate: () =>
                unawaited(openStore(context, ref.read(linkOpenerProvider))),
          ),
        ),
      ),
    ),
  );
}

/// The new version, what changed in it, and the way to Google Play.
class UpdateCard extends ConsumerWidget {
  const UpdateCard({required this.onUpdate, this.onLater, super.key});

  final VoidCallback onUpdate;

  /// Null when the update is necessary.
  final VoidCallback? onLater;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final AppConfig config = ref.watch(appConfigProvider);
    final bool isWorker = ref.watch(
      appPreferencesProvider.select(
        (AppPreferences preferences) => preferences.mode == AppMode.worker,
      ),
    );
    final VoidCallback? onLater = this.onLater;
    final List<String> points = config.whatsNewPoints(
      Localizations.localeOf(context).languageCode,
    );
    // The oldest allowed version can have been raised alone.
    final String version =
        compareVersions(config.latestVersion, config.minVersion) < 0
        ? config.minVersion
        : config.latestVersion;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  BrandPanel(
                    isWorker: isWorker,
                    child: _Header(
                      title: onLater == null
                          ? l10n.updateNeededTitle
                          : l10n.updateTitle,
                      version: l10n.updateVersion(version),
                      installed: l10n.updateInstalled(
                        ref.watch(installedVersionProvider),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          onLater == null
                              ? l10n.updateNeededBody
                              : l10n.updateBody,
                          style: text.bodyLarge?.copyWith(
                            color: context.palette.inkMuted,
                          ),
                        ),
                        if (points.isNotEmpty) ...<Widget>[
                          const SizedBox(height: AppSpacing.lg),
                          Text(l10n.updateWhatsNew, style: text.titleMedium),
                          const SizedBox(height: AppSpacing.md),
                          for (final String point in points) _Point(point),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              AppSpacing.screen,
            ),
            child: Column(
              children: <Widget>[
                AppButton(
                  label: l10n.updateNow,
                  icon: Icons.download,
                  onPressed: onUpdate,
                ),
                if (onLater != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  AppButton(
                    label: l10n.updateLater,
                    kind: AppButtonKind.text,
                    onPressed: onLater,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.version,
    required this.installed,
  });

  final String title;
  final String version;
  final String installed;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.onBrand,
            borderRadius: BorderRadius.circular(AppRadius.input),
          ),
          child: Image.asset(
            'assets/brand/mark.png',
            height: 38,
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(height: AppSpacing.screen),
        Semantics(
          header: true,
          child: Text(
            title,
            style: text.headlineMedium?.copyWith(
              fontSize: 24,
              height: 32 / 24,
              color: AppColors.onBrand,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            DecoratedBox(
              decoration: const ShapeDecoration(
                color: AppColors.amber,
                shape: StadiumBorder(),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: Text(
                  version,
                  style: text.labelLarge?.copyWith(color: AppColors.onAmber),
                ),
              ),
            ),
            Text(
              installed,
              style: text.bodyMedium?.copyWith(color: AppColors.onOrangeMuted),
            ),
          ],
        ),
      ],
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: context.palette.successSoft,
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.check, size: 16, color: context.palette.success),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyLarge),
        ),
      ],
    ),
  );
}
