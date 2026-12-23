import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';
import 'package:kaammitra_mobile/app/router/route_guard.dart';

void main() {
  const AppPreferences firstLaunch = AppPreferences();
  const AppPreferences customer = AppPreferences(startCompleted: true);
  const AppPreferences worker = AppPreferences(
    mode: AppMode.worker,
    startCompleted: true,
  );

  String? go(String location, AppPreferences preferences) =>
      resolveRedirect(location: location, preferences: preferences);

  test('first launch always goes to the start screen', () {
    expect(go(AppRoutes.customerHome, firstLaunch), AppRoutes.start);
    expect(go(AppRoutes.start, firstLaunch), isNull);
  });

  test('a returning person skips the start screen', () {
    expect(go(AppRoutes.start, customer), AppRoutes.customerHome);
    expect(go(AppRoutes.start, worker), AppRoutes.workerDashboard);
  });

  test('each mode stays inside its own section', () {
    expect(go(AppRoutes.workerJobs, customer), AppRoutes.customerHome);
    expect(go(AppRoutes.customerJobs, worker), AppRoutes.workerDashboard);
    expect(go(AppRoutes.customerJobs, customer), isNull);
    expect(go(AppRoutes.workerJobs, worker), isNull);
  });
}
