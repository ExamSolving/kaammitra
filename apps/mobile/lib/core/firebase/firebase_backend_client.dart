import 'package:cloud_functions/cloud_functions.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/firebase/backend_error_mapper.dart';

class FirebaseBackendClient implements BackendClient {
  const FirebaseBackendClient(this._functions);

  /// Connects to the functions in Mumbai, or to the emulator on a computer
  /// when [emulatorHost] is set.
  factory FirebaseBackendClient.connect({String emulatorHost = ''}) {
    final FirebaseFunctions functions = FirebaseFunctions.instanceFor(
      region: 'asia-south1',
    );
    if (emulatorHost.isNotEmpty) {
      functions.useFunctionsEmulator(
        emulatorHost,
        5001,
        automaticHostMapping: false,
      );
    }
    return FirebaseBackendClient(functions);
  }

  final FirebaseFunctions _functions;

  @override
  Future<Map<String, Object?>> call(
    String name, {
    Map<String, Object?> payload = const <String, Object?>{},
    String? requestId,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    try {
      final HttpsCallableResult<Object?> response = await _functions
          .httpsCallable(name, options: HttpsCallableOptions(timeout: timeout))
          .call<Object?>(buildEnvelope(payload, requestId ?? newRequestId()));
      final Object? data = response.data;
      if (data is! Map<Object?, Object?>) {
        throw DataFailure('$name returned no object.');
      }
      return <String, Object?>{
        for (final MapEntry<Object?, Object?> entry in data.entries)
          entry.key.toString(): entry.value,
      };
    } on FirebaseFunctionsException catch (error) {
      throw mapBackendError(status: error.code, details: error.details);
    }
  }
}
