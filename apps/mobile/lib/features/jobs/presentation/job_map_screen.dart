import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/services/link_opener.dart';
import 'package:kaammitra_mobile/core/services/location_service.dart';
import 'package:kaammitra_mobile/core/services/place_map.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/job_contact.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/live_location.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Where the worker has to go: the live position of the customer, or the one
/// that was saved with the address. The marker moves by itself.
class JobMapScreen extends ConsumerStatefulWidget {
  const JobMapScreen({required this.jobId, required this.onBack, super.key});

  final String jobId;
  final VoidCallback onBack;

  @override
  ConsumerState<JobMapScreen> createState() => _JobMapScreenState();
}

class _JobMapScreenState extends ConsumerState<JobMapScreen> {
  StreamSubscription<GeoPosition>? _positions;

  /// Where the worker is. Null when that is not allowed; the map still works.
  GeoPosition? _own;

  @override
  void initState() {
    super.initState();
    unawaited(_findSelf());
  }

  Future<void> _findSelf() async {
    final LocationService location = ref.read(locationServiceProvider);
    try {
      final GeoPosition own = await location.currentPosition();
      if (!mounted) {
        return;
      }
      setState(() => _own = own);
      _positions = location.watchPosition().listen(
        (GeoPosition position) => setState(() => _own = position),
        onError: (Object _) {},
      );
    } on Object {
      // Only the distance is missing then.
    }
  }

  @override
  void dispose() {
    unawaited(_positions?.cancel());
    super.dispose();
  }

  Future<void> _navigate(GeoPosition place) async {
    final String problem = AppLocalizations.of(context).jobNoMap;
    if (!await ref.read(linkOpenerProvider).directions(place) && mounted) {
      showNotice(context, problem);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final AppPalette palette = context.palette;
    final LiveLocation? shared = ref
        .watch(liveLocationProvider(widget.jobId))
        .value;
    final LiveLocation? live =
        shared != null && shared.isSharedAt(DateTime.now()) ? shared : null;
    final JobContact? contact = ref
        .watch(jobContactProvider(widget.jobId))
        .value;
    final GeoPosition? place = live?.position ?? contact?.position;
    final PlaceMapBuilder? map = ref.watch(placeMapProvider);
    final double? km = place == null ? null : _own?.distanceKmTo(place);

    return Scaffold(
      appBar: BrandAppBar(title: l10n.mapTitle, onBack: widget.onBack),
      body: place == null || map == null
          ? MessageView(icon: Icons.location_searching, message: l10n.mapNone)
          : Column(
              children: <Widget>[
                Expanded(
                  child: map(
                    place: place,
                    showsOwnPosition: _own != null,
                    isDark: palette.isDark,
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.screen),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            StatusPill(
                              icon: live != null
                                  ? Icons.my_location
                                  : Icons.home_outlined,
                              label: live != null
                                  ? l10n.mapLive
                                  : l10n.mapSaved,
                              color: live != null
                                  ? palette.success
                                  : palette.primary,
                              background: live != null
                                  ? palette.successSoft
                                  : palette.primarySoft,
                            ),
                            if (live != null)
                              Text(
                                l10n.mapUpdated(
                                  TimeOfDay.fromDateTime(
                                    live.updatedAt,
                                  ).format(context),
                                ),
                                style: text.bodySmall?.copyWith(
                                  color: palette.inkMuted,
                                ),
                              ),
                          ],
                        ),
                        if (km != null) ...<Widget>[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            km < 1
                                ? l10n.mapNear
                                : l10n.areaDistance(km.round()),
                            style: text.titleLarge,
                          ),
                        ],
                        if (contact != null)
                          Text(
                            <String>[contact.line1, contact.landmark]
                                .where((String part) => part.isNotEmpty)
                                .join(', '),
                            style: text.bodyMedium?.copyWith(
                              color: palette.inkMuted,
                            ),
                          ),
                        const SizedBox(height: AppSpacing.md),
                        AppButton(
                          label: l10n.mapStart,
                          icon: Icons.navigation_outlined,
                          onPressed: () => unawaited(_navigate(place)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
