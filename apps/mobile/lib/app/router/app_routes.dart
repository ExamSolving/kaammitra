/// Every path in the app. Links carry only IDs, never private details.
abstract final class AppRoutes {
  static const String start = '/start';
  static const String maintenance = '/maintenance';
  static const String update = '/update';

  static const String login = '/login';
  static const String welcome = '/welcome';
  static const String consent = '/consent';
  static const String blocked = '/blocked';

  /// Messages for both modes.
  static const String notifications = '/notifications';

  /// Help, questions to the team, blocked people and account deletion.
  static const String help = '/help';
  static const String helpAsk = '/help/ask';
  static String helpTicket(String id) => '/help/ticket/$id';
  static const String helpBlocked = '/help/blocked';
  static const String helpDelete = '/help/delete';

  /// [target] is `user`, `job` or `review`. [personId] can be blocked too.
  static String report(String target, String id, {String? personId}) => Uri(
    path: '/report/$target/$id',
    queryParameters: personId == null
        ? null
        : <String, String>{'person': personId},
  ).toString();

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
  static String results(String serviceId) => Uri(
    path: '/c/home/search',
    queryParameters: <String, String>{'service': serviceId},
  ).toString();
  static String resultWorker(String serviceId, String workerId) => Uri(
    path: '/c/home/search/worker/$workerId',
    queryParameters: <String, String>{'service': serviceId},
  ).toString();

  /// The form for an enquiry, filled in like an earlier one.
  static String bookAgain({
    required String enquiryId,
    required String serviceId,
    required String workerId,
  }) => Uri(
    path: '/c/home/search/worker/$workerId/enquiry',
    queryParameters: <String, String>{'service': serviceId, 'again': enquiryId},
  ).toString();
  static String homeWorker(String workerId) => '/c/home/worker/$workerId';
  static String savedWorker(String workerId) => '/c/saved/worker/$workerId';
  static const String customerJobs = '/c/jobs';
  static String customerJob(String id) => '$customerJobs/$id';
  static String review(String bookingId, int? stars) => Uri(
    path: '${customerJob(bookingId)}/review',
    queryParameters: stars == null ? null : <String, String>{'stars': '$stars'},
  ).toString();
  static const String customerSaved = '/c/saved';
  static const String customerProfile = '/c/profile';

  static const String editName = '/c/profile/name';
  static const String addresses = '/c/profile/addresses';
  static const String newAddress = '/c/profile/addresses/new';
  static String editAddress(String id) => '$addresses/$id';

  static const String workerPrefix = '/w/';
  static const String workerDashboard = '/w/dashboard';
  static const String workerJobs = '/w/jobs';
  static String jobMap(String id) => '$workerJobs/$id/map';
  static String workerJob(String id) => '$workerJobs/$id';
  static const String workerProfile = '/w/profile';
  static const String workerMore = '/w/more';
  static String workerRegister(String step) => '/w/profile/register/$step';
  static const String workerSubmit = '/w/profile/submit';
  static const String workerReviews = '/w/profile/reviews';
  static const String workerPlan = '/w/profile/plan';
  static const String workerAppeal = '/w/profile/appeal';
  static String workerEdit(String section) => '/w/profile/edit/$section';

  /// Pages about one's own data. Guests must sign in first.
  static const Set<String> privatePrefixes = <String>{
    '/c/profile/',
    '/c/jobs/',
    '/w/jobs/',
    '/w/profile/',
  };

  /// Where to go when a guest does not want to sign in. A private page would
  /// only lead back to the login, so its tab opens instead.
  static String afterCancelledLogin(String? from) {
    for (final String prefix in privatePrefixes) {
      if (from != null && from.startsWith(prefix)) {
        return prefix.substring(0, prefix.length - 1);
      }
    }
    return from ?? start;
  }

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
