import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Two shared accounts for closed testing. While they are set, the login page
/// offers only them. The numbers come from apps/mobile/test_login.json when the
/// app is built with --test-login. The public version contains none of this.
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

  static const String _customer = String.fromEnvironment('TEST_CUSTOMER');
  static const String _worker = String.fromEnvironment('TEST_WORKER');
  static const String _code = String.fromEnvironment('TEST_CODE');

  /// Null in every normal version.
  static TestLogin? fromBuild() =>
      _customer.isEmpty || _worker.isEmpty || _code.isEmpty
      ? null
      : const TestLogin(customer: _customer, worker: _worker, code: _code);
}

final testLoginProvider = Provider<TestLogin?>((ref) => TestLogin.fromBuild());
