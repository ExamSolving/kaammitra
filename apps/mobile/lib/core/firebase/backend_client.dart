import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Calls Cloud Functions, the only place where trusted changes happen.
/// Every error arrives as an `AppFailure`.
abstract interface class BackendClient {
  /// When a person tries the same action again, pass the same [requestId]. The
  /// backend then returns the first result instead of repeating the action.
  Future<Map<String, Object?>> call(
    String name, {
    Map<String, Object?> payload,
    String? requestId,
    Duration timeout,
  });
}

/// The shape every function expects. See packages/contracts.
Map<String, Object?> buildEnvelope(
  Map<String, Object?> payload,
  String requestId,
) {
  return <String, Object?>{'requestId': requestId, 'payload': payload};
}

final Random _secureRandom = Random.secure();

/// 32 random characters: enough that two requests never share an ID.
String newRequestId() {
  return List<String>.generate(
    16,
    (_) => _secureRandom.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

final backendClientProvider = Provider<BackendClient>(
  (ref) => throw StateError('backendClientProvider is set in bootstrap.'),
);
