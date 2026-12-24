import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/core/utils/money.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Names in the worker's order, main service first.
String serviceNamesOf(
  ListedWorker worker,
  List<ServiceCategory> services,
  String language,
) => <String>[
  for (final String id in worker.serviceIds)
    for (final ServiceCategory service in services)
      if (service.id == id) service.name.resolve(language),
].join(', ');

String priceFrom(AppLocalizations l10n, ListedWorker worker) =>
    switch (worker.startingPricePaise) {
      final int paise => l10n.findPriceFrom(formatPaise(paise)),
      null => l10n.workerPriceAsk,
    };

/// Null when the customer has not chosen a place.
String? distanceText(
  AppLocalizations l10n,
  ListedWorker worker,
  GeoPosition? place,
) {
  final double? km = worker.distanceKmFrom(place);
  if (km == null) {
    return null;
  }
  // Both are middles of places, so small numbers would only look exact.
  return km < 1 ? l10n.findHere : l10n.areaDistance(km.round());
}

String availabilityText(BuildContext context, ListedWorker worker) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final DateTime? from = worker.availableFrom;
  return switch (worker.availabilityAt(DateTime.now())) {
    WorkerAvailability.available => l10n.findAvailable,
    WorkerAvailability.busy => l10n.workerBusy,
    WorkerAvailability.off when from != null => l10n.findAwayUntil(
      MaterialLocalizations.of(context).formatMediumDate(from),
    ),
    WorkerAvailability.off => l10n.workerOff,
  };
}

/// Days with the same times share a line.
String hoursTextOf(BuildContext context, Map<int, OpenHours> hours) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final List<String> days = <String>[
    l10n.dayMon,
    l10n.dayTue,
    l10n.dayWed,
    l10n.dayThu,
    l10n.dayFri,
    l10n.daySat,
    l10n.daySun,
  ];
  String clock(int minutes) =>
      TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60).format(context);

  final Map<OpenHours, List<String>> groups = <OpenHours, List<String>>{};
  for (final MapEntry<int, OpenHours>(key: int day, value: OpenHours open)
      in hours.entries) {
    groups.putIfAbsent(open, () => <String>[]).add(days[day - 1]);
  }
  return <String>[
    for (final MapEntry<OpenHours, List<String>>(
          key: OpenHours open,
          value: List<String> names,
        )
        in groups.entries)
      '${names.join(', ')}: ${clock(open.from)} – ${clock(open.to)}',
  ].join('\n');
}

/// Written the way speakers write it, in every app language.
String languagesText(List<String> codes) => <String>[
  for (final String code in codes)
    ?switch (code) {
      'hi' => 'हिन्दी',
      'bho' => 'भोजपुरी',
      'en' => 'English',
      'ur' => 'اردو',
      _ => null,
    },
].join(', ');
