import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/features/auth/data/auth_error_mapper.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/repositories/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  const FirebaseAuthRepository(this._auth);

  static const Duration _sendTimeout = Duration(seconds: 60);

  final FirebaseAuth _auth;

  @override
  Stream<AuthUser?> watchUser() => _auth.authStateChanges().map(
    (User? user) => user == null
        ? null
        : AuthUser(uid: user.uid, phone: user.phoneNumber ?? ''),
  );

  @override
  Future<CodeRequest> sendCode(
    String phone, {
    required String languageCode,
    CodeRequest? previous,
  }) {
    final Completer<CodeRequest> result = Completer<CodeRequest>();

    void succeed(CodeRequest request) {
      if (!result.isCompleted) {
        result.complete(request);
      }
    }

    void fail(Object error) {
      if (!result.isCompleted) {
        result.completeError(mapAuthError(error));
      }
    }

    Future<void> start() async {
      try {
        await _auth.setLanguageCode(languageCode);
        await _auth.verifyPhoneNumber(
          phoneNumber: phone,
          forceResendingToken: previous?.resendToken,
          verificationCompleted: (PhoneAuthCredential credential) async {
            // Android read the SMS, so nobody has to type the code.
            try {
              await _auth.signInWithCredential(credential);
              succeed(CodeRequest(phone: phone, verificationId: null));
            } on Object catch (error) {
              fail(error);
            }
          },
          verificationFailed: fail,
          codeSent: (String verificationId, int? resendToken) => succeed(
            CodeRequest(
              phone: phone,
              verificationId: verificationId,
              resendToken: resendToken,
            ),
          ),
          codeAutoRetrievalTimeout: (String verificationId) {},
        );
      } on Object catch (error) {
        fail(error);
      }
    }

    unawaited(start());
    return result.future.timeout(
      _sendTimeout,
      onTimeout: () => throw const OfflineFailure('Sending the code'),
    );
  }

  @override
  Future<void> verifyCode(CodeRequest request, String code) async {
    final String? verificationId = request.verificationId;
    if (verificationId == null) {
      return;
    }
    try {
      await _auth.signInWithCredential(
        PhoneAuthProvider.credential(
          verificationId: verificationId,
          smsCode: code,
        ),
      );
    } on Object catch (error) {
      throw mapAuthError(error);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } on Object catch (error) {
      throw mapAuthError(error);
    }
  }
}
