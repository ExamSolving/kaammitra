import 'package:flutter/services.dart';
import 'package:kaammitra_mobile/core/services/connection_service.dart';

/// Android's own check, see ConnectionStream.kt.
class DeviceConnectionService implements ConnectionService {
  const DeviceConnectionService();

  static const EventChannel _channel = EventChannel('kaammitra/connection');

  @override
  Stream<bool> watch() => _channel
      .receiveBroadcastStream()
      .map((Object? isOnline) => isOnline != false)
      .distinct();
}
