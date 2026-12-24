import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/errors/error_reporter.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/catalogue/application/selected_area_controller.dart';

/// Keeps the place on the phone and the one in the account the same. A guest's
/// choice is kept after login, and a new phone gets the place of the account.
final areaSyncProvider = Provider<void>((ref) {
  ref.listen<String?>(selectedAreaIdProvider, (String? previous, String? next) {
    final UserProfile? profile = ref.read(currentProfileProvider);
    if (profile != null && next != null && next != profile.homeAreaId) {
      unawaited(_save(ref, profile.uid, next));
    }
  });

  ref.listen<UserProfile?>(currentProfileProvider, (
    UserProfile? previous,
    UserProfile? next,
  ) {
    // Only at login. Later changes come from this phone.
    if (next == null || next.uid == previous?.uid) {
      return;
    }
    final String? onPhone = ref.read(selectedAreaIdProvider);
    final String? inAccount = next.homeAreaId;
    if (onPhone == null && inAccount != null) {
      ref.read(selectedAreaIdProvider.notifier).selectId(inAccount);
    } else if (onPhone != null && inAccount == null) {
      unawaited(_save(ref, next.uid, onPhone));
    }
  });
});

/// A failure never disturbs the person: the phone remembers the place anyway.
Future<void> _save(Ref ref, String uid, String areaId) async {
  final ErrorReporter reporter = ref.read(errorReporterProvider);
  try {
    await ref
        .read(profileRepositoryProvider)
        .updateDetails(uid, homeAreaId: areaId);
  } on Object catch (error, stack) {
    reporter.record(error, stack, fatal: false);
  }
}
