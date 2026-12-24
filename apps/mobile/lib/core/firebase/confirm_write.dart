import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:kaammitra_mobile/core/firebase/backend_error_mapper.dart';
import 'package:kaammitra_mobile/core/utils/save_status.dart';

/// Waits a short time for the server. Without internet Firestore keeps the
/// change on the phone and sends it later, so that is not an error.
Future<SaveStatus> confirmWrite(Future<void> write) async {
  try {
    await write.timeout(const Duration(seconds: 6));
    return SaveStatus.saved;
  } on TimeoutException {
    return SaveStatus.waiting;
  } on FirebaseException catch (error) {
    throw mapBackendError(status: error.code);
  }
}
