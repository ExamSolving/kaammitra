import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/report.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/support_ticket.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  late FakeSupportRepository support;
  late FakeLinkOpener links;

  setUp(() {
    support = FakeSupportRepository();
    links = FakeLinkOpener();
  });

  Future<void> open(
    WidgetTester tester, {
    bool isGuest = false,
    AccountBlock? block,
    FakeNotificationRepository? notifications,
  }) => pumpApp(
    tester,
    store: returning()..values[PreferenceKeys.areaId] = 'padrauna',
    auth: isGuest
        ? null
        : FakeAuthRepository(
            user: const AuthUser(uid: 'u1', phone: '+919800000001'),
          ),
    profiles: FakeProfileRepository(
      profile: UserProfile(
        uid: 'u1',
        displayName: 'Anita',
        isActive: block == null,
        privacyVersion: 1,
        termsVersion: 1,
        homeAreaId: 'padrauna',
        block: block,
      ),
    ),
    discovery: FakeDiscoveryRepository(<ListedWorker>[ramesh, sunil]),
    jobs: FakeJobRepository(<Enquiry>[testEnquiry()]),
    links: links,
    support: support,
    config: const AppConfig(supportPhone: '+919800000099'),
    notifications: notifications,
  );

  /// Long pages build their end only when it comes near.
  Future<void> tapFar(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(
      find.text(text),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tapText(tester, text);
  }

  Future<void> openWorker(WidgetTester tester) async {
    await tester.tap(find.text('Plumber').first);
    await tester.pumpAndSettle();
    await tapText(tester, 'Ramesh Kumar');
  }

  Future<void> openHelp(WidgetTester tester) async {
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    await tapText(tester, 'Help and support');
  }

  testWidgets('a customer reports a job and blocks the worker', (tester) async {
    await open(tester);
    await tester.tap(find.text('Jobs').last);
    await tester.pumpAndSettle();
    await tapText(tester, 'Ramesh Kumar');
    await tapFar(tester, 'Report or block');

    await tapText(tester, 'Send report');
    expect(find.text('Choose one'), findsOneWidget);
    await tapText(tester, 'Danger or threat');
    expect(find.textContaining('call 112 first'), findsOneWidget);
    await tapText(tester, 'Something else');
    await tapText(tester, 'Send report');
    expect(find.text('Please write what happened'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'He took my old tap');
    await tapText(tester, 'Also block this person');
    support.error = const OfflineFailure('test');
    await tapText(tester, 'Send report');
    expect(find.textContaining('No internet'), findsOneWidget);
    support.error = null;
    await tapText(tester, 'Send report');

    expect(support.requests, hasLength(2));
    expect(support.requests.toSet(), hasLength(1));
    final ReportDraft report = support.reports.single;
    expect(report.target, ReportTarget.job);
    expect(report.targetId, 'enquiry1');
    expect(report.reason, ReportReason.other);
    expect(report.alsoBlock, isTrue);
    // Back on the page of the job.
    expect(find.text('Send report'), findsNothing);
  });

  testWidgets('a blocked worker cannot be contacted until unblocked', (
    tester,
  ) async {
    await open(tester);
    await openWorker(tester);
    await tapFar(tester, 'Report or block');
    await tapText(tester, 'Only block, without a report');
    expect(find.text('Block this person?'), findsOneWidget);
    await tester.tap(find.text('Block'));
    await tester.pumpAndSettle();
    expect(support.reports, isEmpty);
    expect(support.blocked.single.uid, 'ramesh');
    expect(find.text('You blocked this worker.'), findsOneWidget);
    expect(find.text('Send enquiry'), findsNothing);

    await tapText(tester, 'Unblock');
    expect(find.text('Send enquiry'), findsOneWidget);
  });

  testWidgets('blocked workers are not in the results', (tester) async {
    support.blocked = const <BlockedPerson>[
      BlockedPerson(uid: 'ramesh', name: 'Ramesh Kumar'),
    ];
    await open(tester);
    await tester.tap(find.text('Plumber').first);
    await tester.pumpAndSettle();
    expect(find.text('Sunil Yadav'), findsOneWidget);
    expect(find.text('Ramesh Kumar'), findsNothing);
  });

  testWidgets('a guest signs in before reporting', (tester) async {
    await open(tester, isGuest: true);
    await openWorker(tester);
    await tapFar(tester, 'Report or block');
    expect(find.textContaining('so that we can answer you'), findsOneWidget);
    await tapText(tester, 'Sign in');
    expect(find.text('Send code'), findsOneWidget);
  });

  testWidgets('a question goes back and forth', (tester) async {
    await open(tester);
    await openHelp(tester);
    await tapText(tester, 'Call our team');
    expect(links.opened, <String>['call +919800000099']);
    await tapFar(tester, 'Ask a question');

    await tapText(tester, 'Send question');
    expect(find.text('Choose one'), findsOneWidget);
    await tapText(tester, 'The app');
    await tester.enterText(find.byType(TextField), 'It closes by itself');
    await tapText(tester, 'Send question');
    expect(find.text('KM-1001'), findsOneWidget);
    expect(find.text('It closes by itself'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'It works again');
    await tapText(tester, 'Send answer');
    expect(support.messages, hasLength(2));
    await tapText(tester, 'My question is answered');
    expect(find.textContaining('This question is closed'), findsOneWidget);
    expect(find.text('Send answer'), findsNothing);
  });

  testWidgets('an account is deleted only after a clear yes', (tester) async {
    await open(tester);
    await openHelp(tester);
    await tapFar(tester, 'Delete my account');
    Finder button() => find.widgetWithText(AppButton, 'Delete my account');
    await tester.ensureVisible(button());
    await tester.pumpAndSettle();
    await tester.tap(button());
    await tester.pumpAndSettle();
    expect(find.textContaining('We wait 7 days'), findsOneWidget);
    await tapText(tester, 'Go back');
    expect(support.deletion, isNull);

    await tester.ensureVisible(button());
    await tester.tap(button());
    await tester.pumpAndSettle();
    await tester.tap(button().last);
    await tester.pumpAndSettle();
    expect(support.deletion, isNotNull);
    expect(find.textContaining('will be deleted on'), findsOneWidget);
    expect(button(), findsNothing);

    await tapText(tester, 'Keep my account');
    expect(support.deletion, isNull);
    expect(button(), findsOneWidget);
  });

  testWidgets('a message opens the answer of the team', (tester) async {
    support
      ..tickets = <SupportTicket>[testTicket(status: SupportStatus.waitingUser)]
      ..messages = <SupportMessage>[
        SupportMessage(
          text: 'Please open the app again',
          isFromTeam: true,
          at: DateTime(2027),
        ),
      ];
    await open(
      tester,
      notifications: FakeNotificationRepository(<AppNotification>[
        AppNotification(
          id: 'n1',
          title: const LocalizedText(<String, String>{'en': 'Team answered'}),
          body: const LocalizedText(<String, String>{'en': 'Read it'}),
          kind: 'support_ticket',
          targetId: 't1',
          createdAt: DateTime(2026),
          isRead: false,
        ),
      ]),
    );
    await tester.tap(find.byTooltip('New notifications: 1'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Team answered');
    expect(find.text('Please open the app again'), findsOneWidget);
    expect(find.textContaining('KaamMitra team'), findsOneWidget);
  });

  testWidgets('a blocked person reads why and can call', (tester) async {
    await open(
      tester,
      block: (reason: BlockReason.noShow, until: DateTime(2027, 1, 22)),
    );
    expect(find.textContaining('agreed times'), findsOneWidget);
    expect(find.textContaining('works again from'), findsOneWidget);
    await tapText(tester, 'Help and support');
    await tapText(tester, 'Call our team');
    expect(links.opened, <String>['call +919800000099']);
    expect(find.text('Ask a question'), findsNothing);
  });
}
