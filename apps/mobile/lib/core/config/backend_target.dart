import 'package:flutter/foundation.dart';

/// Address of the local backend, or empty for the live Firebase project.
///
/// Live is the default, however the app is started. Only scripts/run_app.sh
/// and "KaamMitra local" in VS Code name a local backend. Builds for the store
/// ignore the setting.
const String emulatorHost = kReleaseMode
    ? ''
    : String.fromEnvironment('EMULATOR_HOST');

const bool isLiveBackend = emulatorHost == '';
