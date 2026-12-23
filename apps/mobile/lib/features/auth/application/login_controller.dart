import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/indian_phone.dart';
import 'package:kaammitra_mobile/features/auth/domain/repositories/auth_repository.dart';

@immutable
class LoginState {
  const LoginState({
    this.request,
    this.isBusy = false,
    this.failure,
    this.sentCount = 0,
  });

  /// Null while the phone number is being entered.
  final CodeRequest? request;
  final bool isBusy;
  final Object? failure;

  /// How many messages were sent. Each one makes the next wait longer.
  final int sentCount;

  /// 30, 60, 120 seconds and so on, at most 5 minutes.
  Duration get resendWait =>
      Duration(seconds: (30 << (sentCount - 1).clamp(0, 4)).clamp(30, 300));
}

class LoginController extends Notifier<LoginState> {
  @override
  LoginState build() => const LoginState();

  Future<void> sendCode(String input, {required String languageCode}) async {
    final IndianPhone? phone = IndianPhone.tryParse(input);
    if (phone == null) {
      state = LoginState(
        failure: const InvalidPhoneFailure('Not an Indian mobile number'),
        sentCount: state.sentCount,
      );
      return;
    }
    await _send(phone.e164, languageCode: languageCode);
  }

  Future<void> resend({required String languageCode}) async {
    final CodeRequest? request = state.request;
    if (request != null) {
      await _send(request.phone, languageCode: languageCode, previous: request);
    }
  }

  Future<void> _send(
    String phone, {
    required String languageCode,
    CodeRequest? previous,
  }) async {
    if (state.isBusy) {
      return;
    }
    final int sentCount = state.sentCount;
    state = LoginState(request: previous, isBusy: true, sentCount: sentCount);
    try {
      final CodeRequest request = await ref
          .read(authRepositoryProvider)
          .sendCode(phone, languageCode: languageCode, previous: previous);
      if (ref.mounted) {
        state = LoginState(
          request: request,
          // Android already signed in, so wait for the next screen.
          isBusy: request.verificationId == null,
          sentCount: sentCount + 1,
        );
      }
    } on Object catch (error) {
      if (ref.mounted) {
        state = LoginState(
          request: previous,
          failure: error,
          sentCount: sentCount,
        );
      }
    }
  }

  Future<void> verify(String code) async {
    final CodeRequest? request = state.request;
    if (request == null || state.isBusy) {
      return;
    }
    final int sentCount = state.sentCount;
    state = LoginState(request: request, isBusy: true, sentCount: sentCount);
    try {
      // On success the session changes and the router leaves this screen.
      await ref
          .read(authRepositoryProvider)
          .verifyCode(request, IndianPhone.toLatinDigits(code));
    } on Object catch (error) {
      if (ref.mounted) {
        state = LoginState(
          request: request,
          failure: error,
          sentCount: sentCount,
        );
      }
    }
  }

  void changePhone() => state = LoginState(sentCount: state.sentCount);
}

final loginControllerProvider =
    NotifierProvider.autoDispose<LoginController, LoginState>(
      LoginController.new,
    );
