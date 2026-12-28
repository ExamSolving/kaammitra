import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_avatar.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/choice_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/icon_choice.dart';
import 'package:kaammitra_mobile/core/design/widgets/list_rows.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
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
    final ThemeMode themeMode = ref.watch(appPreferencesProvider).themeMode;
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
      body: PageScroll(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.xs,
          AppSpacing.screen,
          AppSpacing.xl,
        ),
        children: <Widget>[
          _SessionCard(
            session: session,
            isWorker: isWorker,
            onSignIn: () =>
                context.go(AppRoutes.withReturn(AppRoutes.login, location)),
          ),
          const SizedBox(height: AppSpacing.md),
          if (profile != null) const DeletionCard(),
          // The way to the other side of the app stands out.
          AppCard(
            padding: EdgeInsets.zero,
            child: AppRow(
              icon: Icons.swap_horiz,
              color: isWorker
                  ? context.palette.primary
                  : context.palette.orangeDeep,
              background: isWorker
                  ? context.palette.primarySoft
                  : context.palette.orangeSoft,
              label: isWorker
                  ? l10n.actionSwitchToCustomer
                  : l10n.actionSwitchToWorker,
              body: isWorker ? l10n.modeCustomerBody : l10n.modeWorkerBody,
              onTap: () => preferences.setMode(
                isWorker ? AppMode.customer : AppMode.worker,
              ),
            ),
          ),
          if (profile != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xl),
            RowGroup(
              title: l10n.accountSectionAccount,
              children: <Widget>[
                AppRow(
                  icon: Icons.notifications_outlined,
                  label: l10n.notificationsTitle,
                  onTap: () => context.push<void>(AppRoutes.notifications),
                ),
                if (!isWorker) ...<Widget>[
                  AppRow(
                    icon: Icons.edit_outlined,
                    label: l10n.profileEditName,
                    onTap: () => context.go(AppRoutes.editName),
                  ),
                  AppRow(
                    icon: Icons.location_on_outlined,
                    label: l10n.addressesTitle,
                    onTap: () => context.go(AppRoutes.addresses),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          RowGroup(
            title: l10n.accountSectionSettings,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(AppSpacing.screen),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.accountLanguage,
                      style: text.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      spacing: AppSpacing.sm,
                      children: <Widget>[
                        Expanded(
                          child: ChoiceCard(
                            title: 'हिन्दी',
                            isSelected: language == 'hi',
                            onTap: () => preferences.setLanguage('hi'),
                          ),
                        ),
                        Expanded(
                          child: ChoiceCard(
                            title: 'English',
                            isSelected: language == 'en',
                            onTap: () => preferences.setLanguage('en'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.screen),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.accountTheme,
                      style: text.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    IconChoice<ThemeMode>(
                      selected: themeMode,
                      onChanged: preferences.setThemeMode,
                      options: <(ThemeMode, IconData, String)>[
                        (
                          ThemeMode.light,
                          Icons.light_mode_outlined,
                          l10n.themeLight,
                        ),
                        (
                          ThemeMode.dark,
                          Icons.dark_mode_outlined,
                          l10n.themeDark,
                        ),
                        (
                          ThemeMode.system,
                          Icons.phone_android,
                          l10n.themeSystem,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (profile != null)
                SwitchListTile(
                  title: Text(
                    l10n.profileMarketing,
                    style: text.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(
                    l10n.profileMarketingBody,
                    style: text.bodyMedium?.copyWith(
                      color: context.palette.inkMuted,
                    ),
                  ),
                  value: profile.marketingOptIn,
                  onChanged: (bool value) => unawaited(
                    _setMarketing(context, ref, profile.uid, isAllowed: value),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          RowGroup(
            title: l10n.accountSectionLegal,
            children: <Widget>[
              AppRow(
                icon: Icons.support_agent,
                label: l10n.helpTitle,
                onTap: () => context.push<void>(AppRoutes.help),
              ),
              AppRow(
                icon: Icons.lock_outline,
                label: l10n.legalPrivacy,
                onTap: () => context.push<void>(AppRoutes.legal('privacy')),
              ),
              AppRow(
                icon: Icons.description_outlined,
                label: l10n.legalTerms,
                onTap: () => context.push<void>(AppRoutes.legal('terms')),
              ),
            ],
          ),
          if (isSignedIn) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            AppCard(
              padding: EdgeInsets.zero,
              child: AppRow(
                icon: Icons.logout,
                color: context.palette.error,
                background: context.palette.errorSoft,
                label: l10n.accountSignOut,
                trailing: const SizedBox.shrink(),
                onTap: () => unawaited(_signOut(context, ref)),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text(
            l10n.accountVersion(appVersion),
            textAlign: TextAlign.center,
            style: text.labelMedium?.copyWith(color: context.palette.inkMuted),
          ),
        ],
      ),
    );
  }
}

/// Who is signed in, on the panel of the mode.
class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.session,
    required this.isWorker,
    required this.onSignIn,
  });

  final Session session;
  final bool isWorker;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final (String name, String title, String body) = switch (session) {
      SessionLoading() => ('', l10n.loadingLabel, ''),
      GuestSession() => ('', l10n.accountGuestTitle, l10n.accountGuestBody),
      SignedInSession(:final AuthUser user, :final profile) => (
        profile?.displayName ?? '',
        profile?.displayName ?? '',
        IndianPhone.format(user.phone),
      ),
      SessionProblem(:final AuthUser user, :final Object error) => (
        '',
        IndianPhone.format(user.phone),
        failureMessage(l10n, error),
      ),
    };
    final TextTheme text = Theme.of(context).textTheme;
    return BrandPanel(
      isWorker: isWorker,
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              AppAvatar(name: name, size: 56, isRound: true),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: text.titleLarge?.copyWith(
                        color: AppColors.onBrand,
                      ),
                    ),
                    if (body.isNotEmpty)
                      Text(
                        body,
                        style: text.bodyMedium?.copyWith(
                          color: isWorker
                              ? AppColors.onOrangeMuted
                              : AppColors.onNavyMuted,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 40),
            ],
          ),
          if (session is GuestSession) ...<Widget>[
            const SizedBox(height: AppSpacing.screen),
            AppButton(
              label: l10n.accountSignIn,
              kind: AppButtonKind.secondary,
              onPressed: onSignIn,
            ),
          ],
        ],
      ),
    );
  }
}
