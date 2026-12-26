import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';
import 'package:kaammitra_mobile/app/router/route_guard.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/session.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';

const AuthUser _user = AuthUser(uid: 'u1', phone: '+919800000001');

SignedInSession _signedIn({bool isActive = true, int accepted = 1}) =>
    SignedInSession(
      user: _user,
      profile: UserProfile(
        uid: 'u1',
        displayName: 'Anita',
        isActive: isActive,
        privacyVersion: accepted,
        termsVersion: accepted,
      ),
    );

void main() {
  const AppPreferences firstLaunch = AppPreferences();
  const AppPreferences customer = AppPreferences(startCompleted: true);
  const AppPreferences worker = AppPreferences(
    mode: AppMode.worker,
    startCompleted: true,
  );

  String? go(
    String location, {
    AppPreferences preferences = customer,
    AppConfig config = const AppConfig(),
    Session session = const GuestSession(),
  }) => resolveRedirect(
    uri: Uri.parse(location),
    preferences: preferences,
    config: config,
    session: session,
    installedVersion: '1.2.0',
  );

  test('first launch always goes to the start screen', () {
    expect(go(AppRoutes.customerHome, preferences: firstLaunch), '/start');
    expect(go(AppRoutes.start, preferences: firstLaunch), isNull);
  });

  test('a returning person skips the start screen', () {
    expect(go(AppRoutes.start), AppRoutes.customerHome);
    expect(go(AppRoutes.start, preferences: worker), '/w/dashboard');
  });

  test('each mode stays inside its own section', () {
    expect(go(AppRoutes.workerJobs), AppRoutes.customerHome);
    expect(go(AppRoutes.customerJobs, preferences: worker), '/w/dashboard');
    expect(go(AppRoutes.customerJobs), isNull);
  });

  test('maintenance comes before everything and ends by itself', () {
    const AppConfig maintenance = AppConfig(maintenance: true);
    expect(
      go('/start', preferences: firstLaunch, config: maintenance),
      AppRoutes.maintenance,
    );
    expect(go(AppRoutes.maintenance, config: maintenance), isNull);
    expect(go(AppRoutes.maintenance), AppRoutes.customerHome);
  });

  test('an old version must update', () {
    const AppConfig newer = AppConfig(minVersion: '1.3.0');
    expect(go(AppRoutes.customerHome, config: newer), AppRoutes.update);
    expect(go('/c/home', config: const AppConfig(minVersion: '1.2.0')), isNull);
  });

  test('guests may browse and sign in, but not open account steps', () {
    expect(go(AppRoutes.customerHome), isNull);
    expect(go('/login?from=%2Fc%2Fprofile'), isNull);
    expect(go(AppRoutes.welcome), AppRoutes.customerHome);
  });

  test('private pages ask a guest to sign in and then open', () {
    const String login = '/login?from=%2Fc%2Fprofile%2Faddresses';
    expect(go(AppRoutes.addresses), login);
    expect(go(login, session: _signedIn()), AppRoutes.addresses);
    expect(go(AppRoutes.addresses, session: _signedIn()), isNull);
    expect(go(AppRoutes.customerProfile), isNull);
    expect(
      go(AppRoutes.workerSubmit, preferences: worker),
      '/login?from=%2Fw%2Fprofile%2Fsubmit',
    );
    expect(go(AppRoutes.workerProfile, preferences: worker), isNull);
    expect(go(AppRoutes.workerSubmit), AppRoutes.customerHome);
  });

  test('going back from the login never leads to the login again', () {
    for (final (String? from, String target) in <(String?, String)>[
      (AppRoutes.workerSubmit, AppRoutes.workerProfile),
      (AppRoutes.addresses, AppRoutes.customerProfile),
      ('/c/profile', '/c/profile'),
      (null, AppRoutes.start),
    ]) {
      expect(AppRoutes.afterCancelledLogin(from), target);
    }
  });

  test('after login a customer is back at the same worker', () {
    final String page = AppRoutes.resultWorker('plumber', 'ramesh');
    final String login = AppRoutes.withReturn(AppRoutes.login, page);
    expect(go(page), isNull);
    expect(go(login, session: _signedIn()), page);
    expect(AppRoutes.afterCancelledLogin(page), page);
  });

  test('after login the person returns to where they were', () {
    expect(
      go('/login?from=%2Fc%2Fprofile', session: _signedIn()),
      '/c/profile',
    );
    expect(go('/login', session: _signedIn()), AppRoutes.customerHome);
  });

  test('a return address outside the open mode is ignored', () {
    for (final String from in <String>[
      'https://example.com',
      '//example.com',
      '/w/jobs',
      '/login',
    ]) {
      final String location = AppRoutes.withReturn(AppRoutes.login, from);
      expect(go(location, session: _signedIn()), AppRoutes.customerHome);
    }
  });

  test('a new login completes the profile and keeps the return address', () {
    const SignedInSession isNew = SignedInSession(user: _user, profile: null);
    expect(
      go('/login?from=%2Fc%2Fprofile', session: isNew),
      '/welcome?from=%2Fc%2Fprofile',
    );
    expect(go('/welcome?from=%2Fc%2Fprofile', session: isNew), isNull);
    expect(go('/legal/privacy', session: isNew), isNull);
    expect(go(AppRoutes.area, session: isNew), isNull);
  });

  test('changed terms must be accepted first', () {
    const AppConfig changed = AppConfig(termsVersion: 2);
    expect(
      go('/c/jobs', config: changed, session: _signedIn()),
      '/consent?from=%2Fc%2Fjobs',
    );
    expect(
      go('/c/jobs', config: changed, session: _signedIn(accepted: 2)),
      isNull,
    );
  });

  test('a blocked account sees only the reason', () {
    final SignedInSession blocked = _signedIn(isActive: false);
    expect(go('/c/home', session: blocked), startsWith(AppRoutes.blocked));
    expect(go(AppRoutes.blocked, session: blocked), isNull);
    // The number of the team is there.
    expect(go(AppRoutes.help, session: blocked), isNull);
    expect(
      go(AppRoutes.helpDelete, session: blocked),
      startsWith(AppRoutes.blocked),
    );
  });

  test('nobody is moved while the session is unknown', () {
    expect(go('/login', session: const SessionLoading()), isNull);
    expect(go('/c/home', session: const SessionLoading()), isNull);
  });
}
