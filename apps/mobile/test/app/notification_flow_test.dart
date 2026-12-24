import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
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

  Future<void> open(WidgetTester tester, {bool isGuest = false}) => pumpApp(
    tester,
    store: store,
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
    push = FakePushService(tokenError: Exception('No Google Play services'));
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
    await tester.tap(find.text('Open'));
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
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tapText(tester, 'Sign out');
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();
    expect(devices.tokens, isEmpty);
  });

  testWidgets('guests see no bell', (tester) async {
    await open(tester, isGuest: true);
    expect(find.byIcon(Icons.notifications_outlined), findsNothing);
    expect(devices.tokens, isEmpty);
  });
}
