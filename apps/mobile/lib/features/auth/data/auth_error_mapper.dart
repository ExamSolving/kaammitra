import 'package:firebase_auth/firebase_auth.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';

AppFailure mapAuthError(Object error) {
  return switch (error) {
    AppFailure() => error,
    FirebaseAuthException(:final String code, :final String? message) =>
      switch (mapAuthErrorCode(code)) {
        // Google explains set-up mistakes only in the message. Development
        // builds show it on the page; people never see it.
        UnexpectedFailure() => UnexpectedFailure('$code: ${message ?? '-'}'),
        final AppFailure known => known,
      },
    _ => UnexpectedFailure(error.runtimeType.toString()),
  };
}

AppFailure mapAuthErrorCode(String code) {
  return switch (code) {
    'invalid-phone-number' ||
    'missing-phone-number' => InvalidPhoneFailure(code),
    'invalid-verification-code' ||
    'missing-verification-code' => WrongCodeFailure(code),
    'session-expired' ||
    'code-expired' ||
    'invalid-verification-id' => CodeExpiredFailure(code),
    'too-many-requests' ||
    'quota-exceeded' => TooManyRequestsFailure(code, null),
    'network-request-failed' => OfflineFailure(code),
    'user-disabled' => AccountBlockedFailure(code),
    'app-not-authorized' ||
    'invalid-app-credential' ||
    'missing-client-identifier' ||
    'captcha-check-failed' => UnverifiedAppFailure(code),
    // Includes set-up mistakes, such as phone login being switched off.
    _ => UnexpectedFailure(code),
  };
}
