import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tells whether the phone reaches the internet.
abstract interface class ConnectionService {
  /// Sends the present state first, then every change.
  Stream<bool> watch();
}

final connectionServiceProvider = Provider<ConnectionService>(
  (ref) => throw StateError('connectionServiceProvider is set in bootstrap.'),
);

/// Changing from Wi-Fi to mobile data takes a moment. That is not "offline".
const Duration offlineDelay = Duration(seconds: 2);

/// True until the phone says otherwise, so a mistake never blocks anybody.
final isOnlineProvider = NotifierProvider<ConnectionController, bool>(
  ConnectionController.new,
);

class ConnectionController extends Notifier<bool> {
  Timer? _wait;

  @override
  bool build() {
    final StreamSubscription<bool> changes = ref
        .watch(connectionServiceProvider)
        .watch()
        .listen(_change, onError: (Object _) => _change(true));
    ref.onDispose(() {
      _wait?.cancel();
      unawaited(changes.cancel());
    });
    return true;
  }

  void _change(bool isOnline) {
    if (isOnline) {
      _wait?.cancel();
      _wait = null;
      state = true;
    } else {
      _wait ??= Timer(offlineDelay, () => state = false);
    }
  }
}
