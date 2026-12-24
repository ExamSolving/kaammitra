import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/errors/error_reporter.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/session.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:kaammitra_mobile/features/auth/domain/repositories/profile_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => throw StateError('authRepositoryProvider is set in bootstrap.'),
);

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => throw StateError('profileRepositoryProvider is set in bootstrap.'),
);

/// Work that needs the login one last time. Set in bootstrap.
final beforeSignOutProvider = Provider<Future<void> Function(String uid)>(
  (ref) => (String uid) async {},
);

/// Signs out. The preparation may fail or be slow without internet; that must
/// not keep anybody signed in.
final signOutProvider = Provider<Future<void> Function()>((ref) {
  return () async {
    final AuthRepository repository = ref.read(authRepositoryProvider);
    final ErrorReporter reporter = ref.read(errorReporterProvider);
    final String? uid = ref.read(authUserProvider).value?.uid;
    if (uid != null) {
      try {
        await ref
            .read(beforeSignOutProvider)(uid)
            .timeout(const Duration(seconds: 4));
      } on Object catch (error, stack) {
        reporter.record(error, stack, fatal: false);
      }
    }
    await repository.signOut();
  };
});

final authUserProvider = StreamProvider<AuthUser?>(
  (ref) => ref.watch(authRepositoryProvider).watchUser(),
);

final profileProvider = StreamProvider.autoDispose.family<UserProfile?, String>(
  (ref, String uid) => ref.watch(profileRepositoryProvider).watchProfile(uid),
);

/// The one place that says who is using the app.
final sessionProvider = Provider<Session>((ref) {
  final AsyncValue<AuthUser?> login = ref.watch(authUserProvider);
  if (login.hasError) {
    // Without Firebase the app still works for guests.
    return const GuestSession();
  }
  if (!login.hasValue) {
    return const SessionLoading();
  }
  final AuthUser? user = login.value;
  if (user == null) {
    return const GuestSession();
  }

  final AsyncValue<UserProfile?> profile = ref.watch(profileProvider(user.uid));
  final Object? error = profile.error;
  if (error != null) {
    return SessionProblem(user: user, error: error);
  }
  if (!profile.hasValue) {
    return const SessionLoading();
  }
  return SignedInSession(user: user, profile: profile.value);
});

/// Null for guests, while loading, and before the profile is completed.
final currentProfileProvider = Provider<UserProfile?>(
  (ref) => switch (ref.watch(sessionProvider)) {
    SignedInSession(:final UserProfile? profile) => profile,
    _ => null,
  },
);
