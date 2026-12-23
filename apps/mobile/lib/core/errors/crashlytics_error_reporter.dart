import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:kaammitra_mobile/core/errors/error_reporter.dart';

class CrashlyticsErrorReporter implements ErrorReporter {
  const CrashlyticsErrorReporter(this._crashlytics);

  final FirebaseCrashlytics _crashlytics;

  @override
  void record(Object error, StackTrace? stack, {required bool fatal}) {
    unawaited(_crashlytics.recordError(error, stack, fatal: fatal));
  }
}
