import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/choice_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/services/location_service.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/core/utils/text_search.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/application/selected_area_controller.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Choose a place by name, village, PIN code or phone location.
class AreaPickerScreen extends ConsumerStatefulWidget {
  const AreaPickerScreen({required this.onDone, super.key});

  /// Called after a choice and by the back arrow.
  final VoidCallback onDone;

  @override
  ConsumerState<AreaPickerScreen> createState() => _AreaPickerScreenState();
}

class _AreaPickerScreenState extends ConsumerState<AreaPickerScreen> {
  String _query = '';
  bool _isLocating = false;
  String? _message;

  /// Kept only while this screen is open.
  GeoPosition? _position;

  Future<void> _locate(List<ServiceArea> areas) async {
    setState(() {
      _isLocating = true;
      _message = null;
    });
    String? message;
    GeoPosition? position;
    try {
      position = await ref.read(locationServiceProvider).currentPosition();
    } on Object catch (error) {
      if (mounted) {
        message = failureMessage(AppLocalizations.of(context), error);
      }
    }
    if (!mounted) {
      return;
    }
    if (position != null) {
      final ServiceArea? nearest = nearestArea(position, areas);
      if (nearest != null) {
        _select(nearest);
        return;
      }
      message = AppLocalizations.of(context).areaTooFar;
    }
    setState(() {
      _isLocating = false;
      _message = message;
      _position = position;
    });
  }

  void _select(ServiceArea area) {
    ref.read(selectedAreaIdProvider.notifier).select(area);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: BrandAppBar(title: l10n.areaChoose, onBack: widget.onDone),
      body: ref
          .watch(activeAreasProvider)
          .when(
            skipLoadingOnReload: true,
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.screen),
              child: SkeletonGroup(child: Skeleton(height: 56)),
            ),
            error: (Object error, StackTrace stack) => MessageView(
              icon: Icons.location_off_outlined,
              message: failureMessage(l10n, error),
              actionLabel: l10n.actionRetry,
              onAction: () => ref.invalidate(activeAreasProvider),
            ),
            data: (List<ServiceArea> areas) => _content(l10n, areas),
          ),
    );
  }

  Widget _content(AppLocalizations l10n, List<ServiceArea> areas) {
    final TextTheme text = Theme.of(context).textTheme;
    final String language = Localizations.localeOf(context).languageCode;
    final String? selectedId = ref.watch(selectedAreaIdProvider);
    final GeoPosition? position = _position;
    final String? message = _message;

    final List<ServiceArea> found = searchItems(
      _query,
      areas,
      (ServiceArea area) => area.searchTexts,
    );
    if (position != null && _query.trim().isEmpty) {
      found.sort(
        (ServiceArea a, ServiceArea b) => a.centroid
            .distanceKmTo(position)
            .compareTo(b.centroid.distanceKmTo(position)),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      children: <Widget>[
        AppButton(
          label: l10n.areaUseLocation,
          kind: AppButtonKind.secondary,
          icon: Icons.my_location,
          isLoading: _isLocating,
          onPressed: () => unawaited(_locate(areas)),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          message ?? l10n.areaLocationNote,
          style: text.bodyMedium?.copyWith(
            color: message == null ? AppColors.inkMuted : AppColors.warningText,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppTextField(
          label: l10n.areaSearchLabel,
          onChanged: (String value) => setState(() => _query = value),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (found.isEmpty) Text(l10n.areaNotFound, style: text.bodyLarge),
        for (final ServiceArea area in found) ...<Widget>[
          ChoiceCard(
            title: area.name.resolve(language),
            body: position == null
                ? null
                : l10n.areaDistance(
                    area.centroid.distanceKmTo(position).round(),
                  ),
            isSelected: area.id == selectedId,
            onTap: () => _select(area),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}
