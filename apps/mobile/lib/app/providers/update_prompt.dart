import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaammitra_mobile/app/presentation/update_screen.dart';
import 'package:kaammitra_mobile/app/router/app_router.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/services/installed_version.dart';
import 'package:kaammitra_mobile/core/services/link_opener.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:material_ui/material_ui.dart';

/// How long "Later" is respected. A newer version is offered at once.
const Duration updatePause = Duration(days: 1);

/// Offers an update that is not necessary. It appears only on the first page of
/// a mode, so it never interrupts a form. The router blocks versions that are
/// too old.
final updatePromptProvider = Provider<void>((ref) {
  final GoRouter router = ref.read(appRouterProvider);
  final PreferencesStore store = ref.read(preferencesStoreProvider);
  final String installed = ref.read(installedVersionProvider);
  String? shownVersion;

  Future<void> offer() async {
    final AppConfig config = ref.read(appConfigProvider);
    final String version = config.latestVersion;
    final String path = router.routerDelegate.currentConfiguration.uri.path;
    final BuildContext? context =
        router.routerDelegate.navigatorKey.currentContext;
    if (context == null ||
        shownVersion == version ||
        !config.offersUpdate(installed) ||
        config.requiresUpdate(installed) ||
        (path != AppRoutes.customerHome && path != AppRoutes.workerDashboard) ||
        isUpdatePaused(
          store.getString(PreferenceKeys.updateLater),
          version,
          DateTime.now(),
        )) {
      return;
    }
    shownVersion = version;
    final bool? wantsUpdate = await showUpdateDialog(context);
    if (wantsUpdate ?? false) {
      if (context.mounted) {
        await openStore(context, ref.read(linkOpenerProvider));
      }
    } else {
      await store.setString(
        PreferenceKeys.updateLater,
        '$version ${DateTime.now().millisecondsSinceEpoch}',
      );
    }
  }

  // The page must be built before a dialog can lie on it.
  void offerSoon() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (ref.mounted) {
          unawaited(offer());
        }
      })
      ..ensureVisualUpdate();
  }

  router.routerDelegate.addListener(offerSoon);
  ref
    ..onDispose(() => router.routerDelegate.removeListener(offerSoon))
    ..listen(appConfigProvider, (_, _) => offerSoon());
});

/// [saved] is the version that was put off and the time, as written above.
bool isUpdatePaused(String? saved, String version, DateTime now) {
  final List<String> parts = (saved ?? '').split(' ');
  final int? at = parts.length == 2 ? int.tryParse(parts[1]) : null;
  if (at == null || parts.first != version) {
    return false;
  }
  final Duration passed = now.difference(
    DateTime.fromMillisecondsSinceEpoch(at),
  );
  // A clock that was set back must not hide the update for ever.
  return !passed.isNegative && passed < updatePause;
}
