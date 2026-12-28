import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/config/backend_target.dart';

/// Two shared accounts for closed testing. While they are set, the login page
/// offers only them. A debug version on the live project always has them. A
/// release version has them only when it is built with --test-login, which takes
/// them from apps/mobile/test_login.json. The public version has none of this.
@immutable
class TestLogin {
  const TestLogin({
    required this.customer,
    required this.worker,
    required this.code,
  });

  /// Numbers without +91, listed in Firebase under "Phone numbers for testing".
  final String customer;
  final String worker;
  final String code;

  static const String _customer = String.fromEnvironment(
    'TEST_CUSTOMER',
    defaultValue: kReleaseMode ? '' : '6306937005',
  );
  static const String _worker = String.fromEnvironment(
    'TEST_WORKER',
    defaultValue: kReleaseMode ? '' : '6301995727',
  );
  static const String _code = String.fromEnvironment(
    'TEST_CODE',
    defaultValue: kReleaseMode ? '' : '123456',
  );

  /// Null in every public version, and with the local backend, where each code
  /// is a different one.
  static TestLogin? fromBuild() =>
      !isLiveBackend || _customer.isEmpty || _worker.isEmpty || _code.isEmpty
      ? null
      : const TestLogin(customer: _customer, worker: _worker, code: _code);
}

final testLoginProvider = Provider<TestLogin?>((ref) => TestLogin.fromBuild());
