import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/choice_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/indian_phone.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/session.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/support/presentation/widgets/deletion_card.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Sign in and out, language, mode and legal texts. Used by both modes.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({required this.title, required this.location, super.key});

  final String Function(AppLocalizations l10n) title;

  /// Where to return after signing in.
  final String location;

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool confirmed = await showConfirmDialog(
      context,
      title: l10n.accountSignOutTitle,
      body: l10n.accountSignOutBody,
      confirmLabel: l10n.accountSignOut,
    );
    if (!confirmed) {
      return;
    }
    try {
      await ref.read(signOutProvider)();
    } on Object catch (error) {
      if (context.mounted) {
        showNotice(context, failureMessage(l10n, error));
      }
    }
  }

  Future<void> _setMarketing(
    BuildContext context,
    WidgetRef ref,
    String uid, {
    required bool isAllowed,
  }) async {
    try {
      await ref
          .read(profileRepositoryProvider)
          .updateDetails(uid, marketingOptIn: isAllowed);
    } on Object catch (error) {
      if (context.mounted) {
        showNotice(
          context,
          failureMessage(AppLocalizations.of(context), error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final UserProfile? profile = ref.watch(currentProfileProvider);
    final Session session = ref.watch(sessionProvider);
    final bool isWorker =
        ref.watch(appPreferencesProvider).mode == AppMode.worker;
    final AppPreferencesController preferences = ref.read(
      appPreferencesProvider.notifier,
    );
    final String language = Localizations.localeOf(context).languageCode;
    final bool isSignedIn =
        session is SignedInSession || session is SessionProblem;

    return Scaffold(
      appBar: BrandAppBar(
        title: title(l10n),
        actions: <Widget>[
          if (kDebugMode)
            IconButton(
              icon: const Icon(Icons.palette_outlined),
              tooltip: 'Component gallery',
              onPressed: () => context.push<void>(AppRoutes.gallery),
            ),
          if (isWorker) ModePill(label: l10n.workerModeLabel),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: <Widget>[
          _SessionCard(
            session: session,
            onSignIn: () =>
                context.go(AppRoutes.withReturn(AppRoutes.login, location)),
          ),
          if (profile != null) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            const DeletionCard(),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  _LinkRow(
                    icon: Icons.notifications_outlined,
                    label: l10n.notificationsTitle,
                    onTap: () => context.push<void>(AppRoutes.notifications),
                  ),
                  if (!isWorker) ...<Widget>[
                    const Divider(height: 1, color: AppColors.border),
                    _LinkRow(
                      icon: Icons.edit_outlined,
                      label: l10n.profileEditName,
                      onTap: () => context.go(AppRoutes.editName),
                    ),
                    const Divider(height: 1, color: AppColors.border),
                    _LinkRow(
                      icon: Icons.location_on_outlined,
                      label: l10n.addressesTitle,
                      onTap: () => context.go(AppRoutes.addresses),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: EdgeInsets.zero,
            child: _LinkRow(
              icon: Icons.support_agent,
              label: l10n.helpTitle,
              onTap: () => context.push<void>(AppRoutes.help),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          AppButton(
            label: isWorker
                ? l10n.actionSwitchToCustomer
                : l10n.actionSwitchToWorker,
            kind: AppButtonKind.secondary,
            icon: Icons.swap_horiz,
            onPressed: () => preferences.setMode(
              isWorker ? AppMode.customer : AppMode.worker,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(l10n.accountLanguage, style: text.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          ChoiceCard(
            title: 'हिन्दी',
            isSelected: language == 'hi',
            onTap: () => preferences.setLanguage('hi'),
          ),
          const SizedBox(height: AppSpacing.sm),
          ChoiceCard(
            title: 'English',
            isSelected: language == 'en',
            onTap: () => preferences.setLanguage('en'),
          ),
          if (profile != null) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.profileMarketing, style: text.bodyLarge),
              subtitle: Text(
                l10n.profileMarketingBody,
                style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
              ),
              value: profile.marketingOptIn,
              onChanged: (bool value) => unawaited(
                _setMarketing(context, ref, profile.uid, isAllowed: value),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          AppButton(
            label: l10n.legalPrivacy,
            kind: AppButtonKind.text,
            onPressed: () => context.push<void>(AppRoutes.legal('privacy')),
          ),
          AppButton(
            label: l10n.legalTerms,
            kind: AppButtonKind.text,
            onPressed: () => context.push<void>(AppRoutes.legal('terms')),
          ),
          if (isSignedIn)
            AppButton(
              label: l10n.accountSignOut,
              kind: AppButtonKind.text,
              onPressed: () => unawaited(_signOut(context, ref)),
            ),
          const SizedBox(height: AppSpacing.md),
          Text(
            l10n.accountVersion(appVersion),
            textAlign: TextAlign.center,
            style: text.labelMedium?.copyWith(color: AppColors.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      minTileHeight: 56,
      leading: Icon(icon, color: AppColors.inkMuted),
      title: Text(label, style: Theme.of(context).textTheme.bodyLarge),
      trailing: const Icon(Icons.chevron_right, color: AppColors.inkMuted),
      onTap: onTap,
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session, required this.onSignIn});

  final Session session;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return switch (session) {
      SessionLoading() => _card(context, l10n.loadingLabel, ''),
      GuestSession() => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.accountGuestTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.accountGuestBody,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.screen),
            AppButton(label: l10n.accountSignIn, onPressed: onSignIn),
          ],
        ),
      ),
      SignedInSession(:final AuthUser user, :final profile) => _card(
        context,
        profile?.displayName ?? '',
        IndianPhone.format(user.phone),
      ),
      SessionProblem(:final AuthUser user, :final Object error) => _card(
        context,
        IndianPhone.format(user.phone),
        failureMessage(l10n, error),
      ),
    };
  }

  Widget _card(BuildContext context, String title, String body) {
    final TextTheme text = Theme.of(context).textTheme;
    return AppCard(
      child: Row(
        children: <Widget>[
          const IconBadge(icon: Icons.person_outline),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: text.titleMedium),
                if (body.isNotEmpty)
                  Text(
                    body,
                    style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
