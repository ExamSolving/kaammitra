/// Every path in the app. Links carry only IDs, never private details.
abstract final class AppRoutes {
  static const String start = '/start';
  static const String maintenance = '/maintenance';
  static const String update = '/update';

  static const String login = '/login';
  static const String welcome = '/welcome';
  static const String consent = '/consent';
  static const String blocked = '/blocked';

  /// Choose a locality. Closes with the chosen one.
  static const String area = '/area';
  static String chooseArea(String? selectedId) => selectedId == null
      ? area
      : Uri(
          path: area,
          queryParameters: <String, String>{'selected': selectedId},
        ).toString();

  static const String legalPrefix = '/legal/';
  static String legal(String noticeId) => '$legalPrefix$noticeId';

  /// Component review. Exists only in debug builds.
  static const String gallery = '/gallery';

  static const String customerPrefix = '/c/';
  static const String customerHome = '/c/home';
  static const String customerJobs = '/c/jobs';
  static const String customerSaved = '/c/saved';
  static const String customerProfile = '/c/profile';

  /// Pages about one's own data. Guests must sign in first.
  static const String customerPrivatePrefix = '/c/profile/';
  static const String editName = '/c/profile/name';
  static const String addresses = '/c/profile/addresses';
  static const String newAddress = '/c/profile/addresses/new';
  static String editAddress(String id) => '$addresses/$id';

  static const String workerPrefix = '/w/';
  static const String workerDashboard = '/w/dashboard';
  static const String workerJobs = '/w/jobs';
  static const String workerProfile = '/w/profile';
  static const String workerMore = '/w/more';

  /// Steps that only somebody who signed in can need.
  static const Set<String> accountSteps = <String>{welcome, consent, blocked};

  /// Screens to leave as soon as their reason is gone.
  static const Set<String> passingScreens = <String>{
    '/',
    start,
    maintenance,
    update,
  };

  /// Adds the page to open afterwards.
  static String withReturn(String target, String? from) => from == null
      ? target
      : Uri(
          path: target,
          queryParameters: <String, String>{'from': from},
        ).toString();
}
