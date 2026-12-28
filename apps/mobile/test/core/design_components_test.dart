import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/design/theme/app_theme.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/job_slip.dart';
import 'package:kaammitra_mobile/core/design/widgets/offline_banner.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/design/widgets/trust_labels.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget wrap(Widget child, {String language = 'en', bool isDark = false}) =>
      MaterialApp(
        theme: isDark
            ? AppTheme.dark(isWorkerMode: false)
            : AppTheme.light(isWorkerMode: false),
        locale: Locale(language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Scaffold(body: SingleChildScrollView(child: child)),
      );

  JobSlip slip(JobSlipStatus status, {VoidCallback? onAction}) => JobSlip(
    number: 'KM-1',
    status: status,
    service: 'Electrician',
    person: 'Ramesh Kumar',
    timeText: 'Tomorrow, morning',
    actionLabel: onAction == null ? null : 'Confirm work',
    onAction: onAction,
  );

  for (final String language in <String>['en', 'hi']) {
    testWidgets('components fit a narrow phone with large text ($language)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(
        wrap(
          language: language,
          // One language in each theme covers both.
          isDark: language == 'hi',
          Column(
            children: <Widget>[
              for (final JobSlipStatus status in JobSlipStatus.values)
                slip(status, onAction: () {}),
              for (final AppButtonKind kind in AppButtonKind.values)
                AppButton(
                  label: 'A fairly long button label',
                  icon: Icons.call,
                  kind: kind,
                  onPressed: () {},
                ),
              const AppTextField(label: 'Name', error: 'Enter your name'),
              const AppCard(child: VerifiedBadge()),
              const RatingLabel(rating: 4.6, count: 14),
              const SponsoredLabel(),
              const OfflineBanner(),
              const BrandLogo(),
              const BrandHero(title: 'A long title here', body: 'Some text'),
              const ModePill(label: 'Worker mode'),
              const SkeletonGroup(child: Skeleton(height: 40)),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a loading button ignores taps', (tester) async {
    int taps = 0;
    Widget button({required bool isLoading}) => wrap(
      AppButton(label: 'Send', isLoading: isLoading, onPressed: () => taps++),
    );

    await tester.pumpWidget(button(isLoading: true));
    await tester.tap(find.byType(AppButton));
    expect(taps, 0);

    await tester.pumpWidget(button(isLoading: false));
    await tester.tap(find.byType(AppButton));
    expect(taps, 1);
  });

  testWidgets('a slip shows its new status and runs its action', (
    tester,
  ) async {
    int taps = 0;
    await tester.pumpWidget(
      wrap(slip(JobSlipStatus.waiting, onAction: () => taps++)),
    );
    expect(find.text('Sent'), findsOneWidget);

    await tester.tap(find.text('Confirm work'));
    expect(taps, 1);

    await tester.pumpWidget(wrap(slip(JobSlipStatus.accepted)));
    await tester.pumpAndSettle();
    expect(find.text('Accepted'), findsOneWidget);
    expect(find.text('Sent'), findsNothing);
  });

  testWidgets('dialog returns the choice', (tester) async {
    final List<bool> results = <bool>[];
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (BuildContext context) => AppButton(
            label: 'Open',
            onPressed: () async => results.add(
              await showConfirmDialog(
                context,
                title: 'Cancel this job?',
                body: 'The worker will be told.',
                confirmLabel: 'Cancel job',
              ),
            ),
          ),
        ),
      ),
    );

    for (final String choice in <String>['Go back', 'Cancel job']) {
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(choice));
      await tester.pumpAndSettle();
    }
    expect(results, <bool>[false, true]);
  });

  testWidgets('bottom sheet returns the chosen option', (tester) async {
    String? result;
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (BuildContext context) => AppButton(
            label: 'Open',
            onPressed: () async {
              result = await showOptionSheet<String>(
                context,
                title: 'Reason',
                options: const <SheetOption<String>>[
                  SheetOption<String>(value: 'time', label: 'Wrong time'),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wrong time'));
    await tester.pumpAndSettle();
    expect(result, 'time');
  });
}
