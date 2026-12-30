import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/app/presentation/push_banner.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/app/providers/area_sync.dart';
import 'package:kaammitra_mobile/app/providers/notification_sync.dart';
import 'package:kaammitra_mobile/app/providers/preference_sync.dart';
import 'package:kaammitra_mobile/app/providers/update_prompt.dart';
import 'package:kaammitra_mobile/app/router/app_router.dart';
import 'package:kaammitra_mobile/core/design/theme/app_theme.dart';
import 'package:kaammitra_mobile/core/design/widgets/connection_frame.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class KaamMitraApp extends ConsumerWidget {
  const KaamMitraApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPreferences preferences = ref.watch(appPreferencesProvider);
    final bool isWorker = preferences.mode == AppMode.worker;
    ref.watch(preferenceSyncProvider);
    ref.watch(areaSyncProvider);
    ref.watch(notificationSyncProvider);
    ref.watch(updatePromptProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (BuildContext context) =>
          AppLocalizations.of(context).appName,
      theme: AppTheme.light(isWorkerMode: isWorker),
      darkTheme: AppTheme.dark(isWorkerMode: isWorker),
      themeMode: preferences.themeMode,
      // Null follows the phone until the person chooses a language.
      locale: preferences.languageCode == null
          ? null
          : Locale(preferences.languageCode!),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (BuildContext context, Widget? page) =>
          ConnectionFrame(child: PushBannerLayer(child: page!)),
      scaffoldMessengerKey: ref.watch(messengerKeyProvider),
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
