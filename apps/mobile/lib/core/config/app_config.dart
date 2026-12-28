import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/config/plan_settings.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';

/// Must equal the version in pubspec.yaml; a test checks this.
const String appVersion = '0.1.0';

/// Public settings that change without a new app version. The defaults apply
/// until the backend answers, so the app also opens offline.
class AppConfig {
  const AppConfig({
    this.minVersion = '0.0.0',
    this.latestVersion = '0.0.0',
    this.whatsNew = const LocalizedText(<String, String>{}),
    this.maintenance = false,
    this.privacyVersion = 1,
    this.termsVersion = 1,
    this.catalogueVersion = 0,
    this.supportPhone,
    this.plans = const PlanSettings(),
  });

  /// Older versions are blocked until they are updated.
  final String minVersion;

  /// The newest version in Google Play. Older ones are offered an update.
  final String latestVersion;

  /// What changed in [latestVersion], one point on each line.
  final LocalizedText whatsNew;
  final bool maintenance;
  final int privacyVersion;
  final int termsVersion;

  /// Rises when staff change a service or place. 0 means never.
  final int catalogueVersion;

  /// Set by staff. Null when nobody answers calls yet.
  final String? supportPhone;

  /// Off during the free pilot.
  final PlanSettings plans;

  bool requiresUpdate(String installed) =>
      compareVersions(installed, minVersion) < 0;

  bool offersUpdate(String installed) =>
      compareVersions(installed, latestVersion) < 0;

  /// The points of [whatsNew], without signs that staff put before them.
  List<String> whatsNewPoints(String languageCode) => <String>[
    for (final String line in whatsNew.resolve(languageCode).split('\n'))
      if (line.replaceFirst(RegExp(r'^[\s•*–-]+'), '').trim()
          case final String point when point.isNotEmpty)
        point,
  ];
}

/// Negative when [a] is older than [b]. Unreadable parts count as zero, so a
/// typing mistake in the settings cannot lock everybody out.
int compareVersions(String a, String b) {
  List<int> parts(String version) => <int>[
    for (final String part in version.split('.')) int.tryParse(part) ?? 0,
  ];
  final List<int> left = parts(a);
  final List<int> right = parts(b);
  for (int i = 0; i < 3; i++) {
    final int difference =
        (i < left.length ? left[i] : 0) - (i < right.length ? right[i] : 0);
    if (difference != 0) {
      return difference;
    }
  }
  return 0;
}

abstract interface class AppConfigSource {
  Stream<AppConfig> watch();
}

final appConfigSourceProvider = Provider<AppConfigSource>(
  (ref) => throw StateError('appConfigSourceProvider is set in bootstrap.'),
);

final appConfigStreamProvider = StreamProvider<AppConfig>(
  (ref) => ref.watch(appConfigSourceProvider).watch(),
);

final appConfigProvider = Provider<AppConfig>(
  (ref) => ref.watch(appConfigStreamProvider).value ?? const AppConfig(),
);
