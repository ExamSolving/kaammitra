import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/app/presentation/push_banner.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/services/connection_service.dart';
import 'package:kaammitra_mobile/core/services/push_service.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

AppNotification _message(
  String id,
  String title, {
  String kind = 'worker',
  DateTime? createdAt,
}) => AppNotification(
  id: id,
  title: LocalizedText(<String, String>{'en': title, 'hi': 'हिंदी $title'}),
  body: const LocalizedText(<String, String>{'en': 'Details', 'hi': 'जानकारी'}),
  kind: kind,
  createdAt: createdAt ?? DateTime(2026),
  isRead: false,
);

void main() {
  late FakePreferencesStore store;
  late FakePushService push;
  late FakeDeviceRepository devices;
  late FakeNotificationRepository notifications;

  setUp(() {
    store = returning();
    push = FakePushService();
    devices = FakeDeviceRepository();
    notifications = FakeNotificationRepository();
  });

  Future<void> open(
    WidgetTester tester, {
    bool isGuest = false,
    FakeConnectionService? connection,
  }) => pumpApp(
    tester,
    store: store,
    connection: connection,
    auth: FakeAuthRepository(
      user: isGuest ? null : const AuthUser(uid: 'u1', phone: '+919800000001'),
    ),
    profiles: FakeProfileRepository(
      profile: const UserProfile(
        uid: 'u1',
        displayName: 'Ramesh',
        isActive: true,
        privacyVersion: 1,
        termsVersion: 1,
        homeAreaId: 'padrauna',
      ),
    ),
    push: push,
    devices: devices,
    notifications: notifications,
  );

  testWidgets('a message opens the page it is about, and is then read', (
    tester,
  ) async {
    notifications.items = <AppNotification>[
      _message('n1', 'Your profile is approved'),
    ];
    await open(tester);
    await tester.tap(find.byTooltip('New notifications: 1'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Your profile is approved');

    expect(store.values[PreferenceKeys.appMode], 'worker');
    expect(find.text('Register as a worker'), findsOneWidget);
    expect(find.byTooltip('Notifications'), findsOneWidget);
    expect(notifications.items.single.isRead, isTrue);
  });

  testWidgets('an unknown kind stays in the list; all can be marked as read', (
    tester,
  ) async {
    notifications.items = <AppNotification>[
      _message('n1', 'First', kind: 'future'),
      _message('n2', 'Second', kind: 'future'),
    ];
    await open(tester);
    await tester.tap(find.byTooltip('New notifications: 2'));
    await tester.pumpAndSettle();
    await tapText(tester, 'First');
    expect(find.text('Second'), findsOneWidget);
    await tester.tap(find.byTooltip('Mark all as read'));
    await tester.pumpAndSettle();
    expect(notifications.items.every((item) => item.isRead), isTrue);
  });

  testWidgets('the list works when push does not', (tester) async {
    push = FakePushService(
      allowed: false,
      tokenError: Exception('No Google Play services'),
    );
    await open(tester);
    notifications.add(
      _message(
        'n1',
        'Your change is live',
        createdAt: DateTime.now().add(const Duration(minutes: 1)),
      ),
    );
    await tester.pumpAndSettle();
    // Announced at once, because the app is open.
    expect(find.text('Your change is live'), findsOneWidget);
    await tester.tap(find.text('Your change is live'));
    await tester.pumpAndSettle();
    expect(notifications.items.single.isRead, isTrue);
    expect(devices.tokens, isEmpty);
  });

  testWidgets('a tap on a push message opens the page', (tester) async {
    notifications.items = <AppNotification>[_message('n1', 'Approved')];
    await open(tester);
    push.tapped.add(const PushTap(notificationId: 'n1', kind: 'worker'));
    await tester.pumpAndSettle();
    expect(find.text('Register as a worker'), findsOneWidget);
    expect(notifications.items.single.isRead, isTrue);
  });

  testWidgets('explains before asking, and helps after a refusal', (
    tester,
  ) async {
    push = FakePushService(allowed: false, grantsPermission: false);
    await open(tester);
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Turn on notifications');
    expect(find.text('Notifications are off'), findsOneWidget);
    await tapText(tester, 'Open settings');
    expect(push.openedSettings, isTrue);
  });

  testWidgets('the card disappears once messages are allowed', (tester) async {
    push = FakePushService(allowed: false);
    await open(tester);
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Turn on notifications');
    expect(find.text('Turn on notifications'), findsNothing);
  });

  testWidgets('the phone is known only while somebody is signed in', (
    tester,
  ) async {
    await open(tester);
    expect(devices.tokens, <String, String>{'u1': 'address-1'});
    await tapText(tester, 'Profile');
    await tapText(tester, 'Sign out');
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();
    expect(devices.tokens, isEmpty);
  });

  testWidgets('the phone shows a message while the app is open', (
    tester,
  ) async {
    await open(tester);
    const PushMessage message = PushMessage(
      notificationId: 'n1',
      kind: 'worker',
      title: 'New job: Plumber',
    );
    push.arrived.add(message);
    await tester.pumpAndSettle();
    expect(push.shown, <PushMessage>[message]);
    // No second one inside the app.
    expect(find.text('New job: Plumber'), findsNothing);
    push.tapped.add(const PushTap(notificationId: 'n1', kind: 'worker'));
    await tester.pumpAndSettle();
    expect(find.text('Register as a worker'), findsOneWidget);
  });

  testWidgets('without permission the app shows its own banner, once', (
    tester,
  ) async {
    push = FakePushService(allowed: false);
    await open(tester);
    const PushMessage message = PushMessage(
      notificationId: 'n1',
      kind: 'worker',
      title: 'Your profile is approved',
      body: 'Customers can find you now.',
    );
    push.arrived.add(message);
    await tester.pumpAndSettle();
    expect(find.text('Your profile is approved'), findsOneWidget);
    expect(push.signals, 1);

    // The list brings the same message a moment later.
    notifications.add(
      _message(
        'n1',
        'Your profile is approved',
        createdAt: DateTime.now().add(const Duration(minutes: 1)),
      ),
    );
    await tester.pumpAndSettle();
    expect(push.signals, 1);

    await tester.pump(bannerTime);
    await tester.pumpAndSettle();
    expect(find.text('Your profile is approved'), findsNothing);
    expect(notifications.items.single.isRead, isFalse);
  });

  testWidgets('the open list shows a new message without a banner', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    push.arrived.add(
      const PushMessage(notificationId: 'n1', kind: 'worker', title: 'One'),
    );
    await tester.pumpAndSettle();
    expect(find.text('One'), findsNothing);
    expect(push.signals, 1);
  });

  testWidgets('a banner can be swiped away or opened', (tester) async {
    push = FakePushService(allowed: false);
    await open(tester);
    push.arrived.add(
      const PushMessage(notificationId: 'n1', kind: 'worker', title: 'One'),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.text('One'), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.text('One'), findsNothing);

    push.arrived.add(
      const PushMessage(notificationId: 'n2', kind: 'worker', title: 'Two'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Two'));
    await tester.pumpAndSettle();
    expect(find.text('Two'), findsNothing);
    expect(find.text('Register as a worker'), findsOneWidget);
    // It also leaves the phone's notification bar.
    expect(push.cleared, contains('n2'));
  });

  testWidgets('nothing appears twice when the app comes back', (tester) async {
    await open(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    final DateTime soon = DateTime.now().add(const Duration(minutes: 1));
    notifications.add(_message('n1', 'Shown by Android', createdAt: soon));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Shown by Android'), findsNothing);
    expect(push.shown, isEmpty);
  });

  testWidgets('a phone that could not register tries again online', (
    tester,
  ) async {
    push.tokenError = const OfflineFailure('test');
    final FakeConnectionService connection = FakeConnectionService();
    await open(tester, connection: connection);
    expect(devices.tokens, isEmpty);
    push.tokenError = null;
    connection.changes.add(false);
    await tester.pump(offlineDelay);
    await tester.pump();
    connection.changes.add(true);
    await tester.pumpAndSettle();
    expect(devices.tokens, <String, String>{'u1': 'address-1'});
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  group('the list', () {
    Future<void> openList(WidgetTester tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('New notifications: 3'));
      await tester.pumpAndSettle();
    }

    setUp(() {
      final DateTime now = DateTime.now();
      notifications.items = <AppNotification>[
        _message('a', 'Apple', kind: 'sent_enquiry', createdAt: now),
        _message(
          'b',
          'Banana',
          createdAt: now.subtract(const Duration(days: 1)),
        ),
        _message('c', 'Cherry', kind: 'news'),
      ];
    });

    testWidgets('is grouped by day and can be filtered', (tester) async {
      await openList(tester);
      for (final String title in <String>['Today', 'Yesterday', 'Earlier']) {
        expect(find.text(title), findsOneWidget);
      }
      await tester.tap(find.widgetWithText(ChoiceChip, 'Jobs'));
      await tester.pumpAndSettle();
      expect(find.text('Apple'), findsOneWidget);
      expect(find.text('Banana'), findsNothing);
      await tester.tap(find.byTooltip('Mark all as read'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Unread'));
      await tester.pumpAndSettle();
      expect(find.text('You have read everything.'), findsOneWidget);
    });

    testWidgets('a swipe deletes one, and undo brings it back', (tester) async {
      await openList(tester);
      await tester.drag(find.text('Apple'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('Apple'), findsNothing);
      expect(notifications.items, hasLength(3));
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Apple'), findsOneWidget);

      await tester.drag(find.text('Apple'), const Offset(500, 0));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(notifications.items.map((item) => item.id), <String>['b', 'c']);
      expect(push.cleared, contains('a'));
    });

    testWidgets('several can be selected and deleted', (tester) async {
      await openList(tester);
      await tester.longPress(find.text('Apple'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      await tester.tap(find.text('Cherry'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete 2 messages?'), findsOneWidget);
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(notifications.items.single.id, 'b');
      expect(find.text('Notifications'), findsOneWidget);
    });

    testWidgets('all can be selected and marked as read', (tester) async {
      await openList(tester);
      await tester.tap(find.byTooltip('Select messages'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Select all'));
      await tester.pumpAndSettle();
      expect(find.text('3 selected'), findsOneWidget);
      await tester.tap(find.text('Mark as read'));
      await tester.pumpAndSettle();
      expect(notifications.items.every((item) => item.isRead), isTrue);
    });

    testWidgets('a refused deletion brings the message back', (tester) async {
      notifications.error = const OfflineFailure('test');
      await openList(tester);
      await tester.longPress(find.text('Apple'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(find.text('Apple'), findsOneWidget);
    });

    testWidgets('fits with text at twice the size', (tester) async {
      store = returning(language: 'hi');
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester);
      await tester.tap(find.byIcon(Icons.notifications_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.checklist));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('guests see no bell', (tester) async {
    await open(tester, isGuest: true);
    expect(find.byIcon(Icons.notifications_outlined), findsNothing);
    expect(devices.tokens, isEmpty);
  });
}
