import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/features/notifications/application/device_registrar.dart';
import 'package:kaammitra_mobile/features/notifications/data/models/notification_model.dart';
import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';

import '../../helpers/fakes.dart';

void main() {
  group('a saved message', () {
    final Map<String, dynamic> data = <String, dynamic>{
      'type': 'something_new',
      'title': <String, dynamic>{'en': 'Hello', 'hi': 'नमस्ते'},
      'body': <String, dynamic>{'en': 'World', 'hi': 'दुनिया'},
      'target': <String, dynamic>{'kind': 'future', 'id': 'x'},
      'readAt': null,
      'createdAt': Timestamp.fromDate(DateTime(2027)),
    };

    test('is shown even when this app does not know its kind', () {
      final AppNotification item = notificationFromData('n1', data)!;
      expect(item.title.resolve('hi'), 'नमस्ते');
      expect(item.kind, 'future');
      expect(item.isRead, isFalse);
    });

    test('counts as read at once, also without internet', () {
      expect(
        notificationFromData('n1', data, hasPendingWrites: true)!.isRead,
        isTrue,
      );
    });

    test('without text is left out', () {
      expect(
        notificationFromData('n1', <String, dynamic>{...data, 'title': null}),
        isNull,
      );
    });
  });

  group('this phone', () {
    late FakePushService push;
    late FakeDeviceRepository devices;
    late DeviceRegistrar registrar;

    setUp(() {
      push = FakePushService();
      devices = FakeDeviceRepository();
      registrar = DeviceRegistrar(
        push: push,
        devices: devices,
        store: FakePreferencesStore(),
      );
    });

    test('keeps one random name', () async {
      await registrar.register('u1');
      await registrar.register('u1');
      expect(devices.deviceIds.single, matches(RegExp(r'^[a-f0-9]{32}$')));
    });

    test('belongs to nobody after signing out', () async {
      await registrar.register('u1');
      await registrar.remove('u1');
      expect(devices.tokens, isEmpty);
      expect(await push.token(), 'address-2');
    });

    test('gets a new address when signing out did not finish', () async {
      await registrar.register('u1');
      devices.error = const OfflineFailure('test');
      await expectLater(registrar.remove('u1'), throwsA(isA<OfflineFailure>()));
      await registrar.register('u2');
      expect(devices.tokens['u2'], isNot(devices.tokens['u1']));
    });
  });
}
