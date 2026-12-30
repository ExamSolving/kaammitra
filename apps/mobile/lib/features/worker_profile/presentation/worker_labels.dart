import 'package:kaammitra_mobile/core/utils/money.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_review.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/working_hours.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

extension WorkerSectionText on WorkerSection {
  String title(AppLocalizations l10n) => switch (this) {
    WorkerSection.basics => l10n.workerStepBasics,
    WorkerSection.plan => l10n.planTitle,
    WorkerSection.services => l10n.workerStepServices,
    WorkerSection.work => l10n.workerStepWork,
    WorkerSection.area => l10n.workerStepArea,
    WorkerSection.photos => l10n.workerStepPhotos,
    WorkerSection.hours => l10n.workerStepHours,
  };

  IconData get icon => switch (this) {
    WorkerSection.basics => Icons.person_outline,
    WorkerSection.plan => Icons.workspace_premium_outlined,
    WorkerSection.services => Icons.handyman_outlined,
    WorkerSection.work => Icons.currency_rupee,
    WorkerSection.area => Icons.location_on_outlined,
    WorkerSection.photos => Icons.photo_camera_outlined,
    WorkerSection.hours => Icons.schedule,
  };
}

extension SpokenLanguageText on SpokenLanguage {
  /// Written the way speakers write it, in every app language.
  String get label => switch (this) {
    SpokenLanguage.hi => 'हिन्दी',
    SpokenLanguage.bho => 'भोजपुरी',
    SpokenLanguage.en => 'English',
    SpokenLanguage.ur => 'اردو',
  };
}

extension WeekdayText on Weekday {
  String short(AppLocalizations l10n) => switch (this) {
    Weekday.mon => l10n.dayMon,
    Weekday.tue => l10n.dayTue,
    Weekday.wed => l10n.dayWed,
    Weekday.thu => l10n.dayThu,
    Weekday.fri => l10n.dayFri,
    Weekday.sat => l10n.daySat,
    Weekday.sun => l10n.daySun,
  };
}

TimeOfDay timeOfDay(DayMinutes minutes) =>
    TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);

String hoursText(BuildContext context, WorkingHours hours) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final String days = <String>[
    for (final Weekday day in Weekday.values)
      if (hours.days.contains(day)) day.short(l10n),
  ].join(', ');
  return '$days\n${timeOfDay(hours.from).format(context)} – '
      '${timeOfDay(hours.to).format(context)}';
}

String priceText(AppLocalizations l10n, int? paise) =>
    paise == null ? l10n.workerPriceAsk : formatPaise(paise);

/// Null for "other" and for codes of a newer version; the message explains
/// those. See packages/contracts/worker_reasons.json.
String? reasonText(AppLocalizations l10n, String? code) => switch (code) {
  'photo_unclear' => l10n.reasonPhotoUnclear,
  'name_wrong' => l10n.reasonNameWrong,
  'services_unclear' => l10n.reasonServicesUnclear,
  'not_reachable' => l10n.reasonNotReachable,
  'identity_missing' => l10n.reasonIdentityMissing,
  'outside_area' => l10n.reasonOutsideArea,
  'complaint' => l10n.reasonComplaint,
  'no_show' => l10n.reasonNoShow,
  'unsafe' => l10n.reasonUnsafe,
  'fake_details' => l10n.reasonFakeDetails,
  _ => null,
};

/// The reason and the message of staff, or null when there is neither.
String? answerText(AppLocalizations l10n, WorkerReview review) {
  final String text = <String>[
    ?reasonText(l10n, review.reasonCode),
    ?review.message,
  ].join('\n');
  return text.isEmpty ? null : text;
}
