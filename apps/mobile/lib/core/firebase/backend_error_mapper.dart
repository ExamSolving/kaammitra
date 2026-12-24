import 'package:kaammitra_mobile/core/errors/app_failure.dart';

/// Turns a refused or failed call into an [AppFailure]. [status] is the
/// Firebase status; [details] holds our own code from packages/contracts.
AppFailure mapBackendError({required String status, Object? details}) {
  final Map<Object?, Object?> values = details is Map<Object?, Object?>
      ? details
      : const <Object?, Object?>{};
  final Object? code = values['code'];

  if (code is String) {
    return switch (code) {
      'sign-in-required' => SignInRequiredFailure(code),
      'app-not-verified' => UnverifiedAppFailure(code),
      'profile-required' => ProfileRequiredFailure(code),
      'account-blocked' => AccountBlockedFailure(code),
      'permission-denied' ||
      'second-factor-required' => PermissionFailure(code),
      'invalid-input' => InvalidInputFailure(code, _fields(values['fields'])),
      'too-many-requests' => TooManyRequestsFailure(
        code,
        _duration(values['retryAfterSeconds']),
      ),
      'request-conflict' ||
      'not-allowed-now' => ConflictFailure(code, _fields(values['fields'])),
      'not-found' => DataFailure(code),
      _ => UnexpectedFailure(code),
    };
  }

  return switch (status) {
    // Android reports a lost connection as "internal". Our own functions
    // always add a code, so without one the call did not get through.
    'unavailable' ||
    'deadline-exceeded' ||
    'internal' => OfflineFailure(status),
    'unauthenticated' => SignInRequiredFailure(status),
    'permission-denied' => PermissionFailure(status),
    'not-found' => DataFailure(status),
    _ => UnexpectedFailure(status),
  };
}

List<String> _fields(Object? value) => value is List<Object?>
    ? value.whereType<String>().toList(growable: false)
    : const <String>[];

Duration? _duration(Object? seconds) =>
    seconds is num ? Duration(seconds: seconds.toInt()) : null;
