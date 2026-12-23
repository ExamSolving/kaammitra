import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

abstract interface class ErrorReporter {
  void record(Object error, StackTrace? stack, {required bool fatal});
}

class ConsoleErrorReporter implements ErrorReporter {
  const ConsoleErrorReporter();

  @override
  void record(Object error, StackTrace? stack, {required bool fatal}) {
    developer.log(
      fatal ? 'Fatal error' : 'Error',
      name: 'kaammitra',
      error: error,
      stackTrace: stack,
    );
  }
}

final errorReporterProvider = Provider<ErrorReporter>(
  (ref) => const ConsoleErrorReporter(),
);
