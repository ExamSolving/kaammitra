import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/application/selected_area_controller.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/catalogue/presentation/area_bar.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_limits.dart';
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
  late String? _areaId =
      widget.profile.homeAreaId ?? ref.read(selectedAreaProvider)?.id;
  late int _radiusKm = widget.profile.radiusKm ?? 5;
  bool _showErrors = false;

  Future<void> _choose() async {
    final ServiceArea? area = await widget.onChooseArea(_areaId);
    if (area != null && mounted) {
      setState(() => _areaId = area.id);
    }
  }

  Future<bool?> _save() async {
    final String? areaId = _areaId;
    if (areaId == null) {
      setState(() => _showErrors = true);
      return null;
    }
    await ref
        .read(workerRepositoryProvider)
        .saveArea(areaId: areaId, radiusKm: _radiusKm);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final String language = Localizations.localeOf(context).languageCode;
    final String? areaId = _areaId;
    final List<ServiceArea> covered = areaId == null
        ? const <ServiceArea>[]
        : ref.watch(
            workerCoverageProvider((areaId: areaId, radiusKm: _radiusKm)),
          );

    return SectionForm(
      saveLabel: widget.saveLabel,
      onSave: _save,
      onSaved: widget.onSaved,
      builder: (BuildContext context, {required bool isEnabled}) => <Widget>[
        SectionLabel(l10n.workerHomeArea, note: l10n.workerHomeAreaNote),
        AreaField(
          area: areaId == null ? null : ref.watch(areaByIdProvider(areaId)),
          error: _showErrors && areaId == null ? l10n.addressAreaError : null,
          onTap: isEnabled ? () => unawaited(_choose()) : null,
        ),
        const SizedBox(height: AppSpacing.xl),
        SectionLabel(l10n.workerRadius(_radiusKm)),
        Slider(
          min: 1,
          max: WorkerLimits.radiusKm.toDouble(),
          divisions: WorkerLimits.radiusKm - 1,
          value: _radiusKm.toDouble(),
          label: l10n.areaDistance(_radiusKm),
          semanticFormatterCallback: (double value) =>
              l10n.areaDistance(value.round()),
          onChanged: isEnabled
              ? (double value) => setState(() => _radiusKm = value.round())
              : null,
        ),
        if (covered.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Text(l10n.workerCoverage(covered.length), style: text.titleMedium),
          Text(
            covered
                .map((ServiceArea area) => area.name.resolve(language))
                .join(', '),
            style: text.bodyLarge?.copyWith(color: AppColors.inkMuted),
          ),
        ],
      ],
    );
  }
}
