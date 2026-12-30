import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/application/selected_area_controller.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/catalogue/presentation/area_bar.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/section_form.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

typedef ChooseArea = Future<ServiceArea?> Function(String? selectedId);

/// Where the worker starts, and how far they go. Shows the places at once.
class AreaForm extends ConsumerStatefulWidget {
  const AreaForm({
    required this.profile,
    required this.onChooseArea,
    required this.saveLabel,
    required this.onSaved,
    super.key,
  });

  final WorkerProfile profile;
  final ChooseArea onChooseArea;
  final String saveLabel;
  final ValueChanged<bool> onSaved;

  @override
  ConsumerState<AreaForm> createState() => _AreaFormState();
}

class _AreaFormState extends ConsumerState<AreaForm> {
  /// Null until the worker chooses another area here.
  String? _chosenId;
  late int _radiusKm = widget.profile.radiusKm ?? 5;
  bool _showErrors = false;

  Future<void> _choose() async {
    final ServiceArea? area = await widget.onChooseArea(
      _areaId(ref.read(selectedAreaProvider)),
    );
    if (area != null && mounted) {
      setState(() => _chosenId = area.id);
    }
  }

  /// Starts with the area chosen on this phone, also when the list of areas
  /// arrives only while this page is open.
  String? _areaId(ServiceArea? onPhone) =>
      _chosenId ?? widget.profile.homeAreaId ?? onPhone?.id;

  /// What was saved with a larger plan may stay. Customers then find the
  /// worker only as far as the plan goes.
  /// The slider ends here. One step more means every place.
  static const int _lastStep = 60;

  int _maxRadius(int limit) => math.max(limit, widget.profile.radiusKm ?? 0);

  Future<bool?> _save() async {
    final String? areaId = _areaId(ref.read(selectedAreaProvider));
    if (areaId == null) {
      setState(() => _showErrors = true);
      return null;
    }
    await ref
        .read(workerRepositoryProvider)
        .saveArea(
          areaId: areaId,
          radiusKm: math.min(
            _radiusKm,
            _maxRadius(ref.read(entryLimitsProvider).radiusKm),
          ),
        );
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String language = Localizations.localeOf(context).languageCode;
    final String? areaId = _areaId(ref.watch(selectedAreaProvider));
    final int limit = ref.watch(ownLimitsProvider).radiusKm;
    final int max = _maxRadius(ref.watch(entryLimitsProvider).radiusKm);
    final int radius = math.min(_radiusKm, max);
    final bool isAnywhere = radius > _lastStep;
    final int steps = math.min(max, _lastStep + 1);
    final String distance = isAnywhere
        ? l10n.planOpen
        : l10n.areaDistance(radius);
    final List<ServiceArea> covered = areaId == null
        ? const <ServiceArea>[]
        : ref.watch(
            workerCoverageProvider((
              areaId: areaId,
              radiusKm: math.min(radius, limit),
            )),
          );

    return SectionForm(
      saveLabel: widget.saveLabel,
      onSave: _save,
      onSaved: widget.onSaved,
      builder: (BuildContext context, {required bool isEnabled}) => <Widget>[
        FormSection(
          title: l10n.workerHomeArea,
          note: l10n.workerHomeAreaNote,
          children: <Widget>[
            AreaField(
              area: areaId == null ? null : ref.watch(areaByIdProvider(areaId)),
              error: _showErrors && areaId == null
                  ? l10n.addressAreaError
                  : null,
              onTap: isEnabled ? () => unawaited(_choose()) : null,
            ),
          ],
        ),
        FormSection(
          title: isAnywhere ? l10n.workerRadiusAny : l10n.workerRadius(radius),
          children: <Widget>[
            Slider(
              min: 1,
              max: steps.toDouble(),
              divisions: steps > 1 ? steps - 1 : null,
              value: math.min(radius, steps).toDouble(),
              label: distance,
              semanticFormatterCallback: (_) => distance,
              onChanged: isEnabled
                  ? (double value) => setState(() {
                      final int step = value.round();
                      _radiusKm = step > _lastStep ? max : step;
                    })
                  : null,
            ),
            if (radius > limit) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              NoticeBox(
                icon: Icons.visibility_off_outlined,
                tone: NoticeTone.warning,
                message: l10n.planShorterWay(limit),
              ),
            ],
            if (covered.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              NoticeBox(
                icon: Icons.map_outlined,
                tone: NoticeTone.success,
                title: l10n.workerCoverage(covered.length),
                message: covered
                    .map((ServiceArea area) => area.name.resolve(language))
                    .join(', '),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
