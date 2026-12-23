import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';

/// Who is using the app right now.
sealed class Session {
  const Session();
}

/// Not known yet. Guests can already browse.
final class SessionLoading extends Session {
  const SessionLoading();
}

final class GuestSession extends Session {
  const GuestSession();
}

final class SignedInSession extends Session {
  const SignedInSession({required this.user, required this.profile});

  final AuthUser user;

  /// Null right after the first login, before the profile is completed.
  final UserProfile? profile;
}

/// Signed in, but the profile could not be loaded.
final class SessionProblem extends Session {
  const SessionProblem({required this.user, required this.error});

  final AuthUser user;
  final Object error;
}
