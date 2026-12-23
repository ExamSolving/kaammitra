/// Every path in the app. Links carry only IDs, never private details.
abstract final class AppRoutes {
  static const String start = '/start';

  /// Component review. Exists only in debug builds.
  static const String gallery = '/gallery';

  static const String customerPrefix = '/c/';
  static const String customerHome = '/c/home';
  static const String customerJobs = '/c/jobs';
  static const String customerSaved = '/c/saved';
  static const String customerProfile = '/c/profile';

  static const String workerPrefix = '/w/';
  static const String workerDashboard = '/w/dashboard';
  static const String workerJobs = '/w/jobs';
  static const String workerProfile = '/w/profile';
  static const String workerMore = '/w/more';
}
