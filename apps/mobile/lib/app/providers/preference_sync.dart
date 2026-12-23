import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/core/errors/error_reporter.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/session.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';

/// Copies language and mode changes to the account, so that notifications
/// arrive in the right language. A failure never disturbs the person.
final preferenceSyncProvider = Provider<void>((ref) {
  ref.listen(appPreferencesProvider, (
    AppPreferences? previous,
    AppPreferences next,
  ) {
    final Session session = ref.read(sessionProvider);
    final String? language = next.languageCode;
    if (previous == next || language == null) {
      return;
    }
    if (session case SignedInSession(profile: final UserProfile profile)) {
      unawaited(
        _save(ref, profile.uid, language: language, mode: next.mode.name),
      );
    }
  });
});

Future<void> _save(
  Ref ref,
  String uid, {
  required String language,
  required String mode,
}) async {
  final ErrorReporter reporter = ref.read(errorReporterProvider);
  try {
    await ref
        .read(profileRepositoryProvider)
        .savePreferences(uid, languageCode: language, activeMode: mode);
  } on Object catch (error, stack) {
    reporter.record(error, stack, fatal: false);
  }
}
