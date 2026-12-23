import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';

/// An SMS that was sent. Keep it to check the code or to send it again.
class CodeRequest {
  const CodeRequest({
    required this.phone,
    required this.verificationId,
    this.resendToken,
  });

  final String phone;

  /// Null when Android read the SMS itself and the person is already signed in.
  final String? verificationId;
  final int? resendToken;
}

/// Every method throws an `AppFailure` on error.
abstract interface class AuthRepository {
  /// Emits null for a guest.
  Stream<AuthUser?> watchUser();

  Future<CodeRequest> sendCode(
    String phone, {
    required String languageCode,
    CodeRequest? previous,
  });

  Future<void> verifyCode(CodeRequest request, String code);

  Future<void> signOut();
}
