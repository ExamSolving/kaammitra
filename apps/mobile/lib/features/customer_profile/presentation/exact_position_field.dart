import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/services/location_service.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Saves the exact place while the person stands there. Optional, and it needs
/// no map.
class ExactPositionField extends ConsumerStatefulWidget {
  const ExactPositionField({
    required this.position,
    required this.area,
    required this.isEnabled,
    required this.onChanged,
    super.key,
  });

  /// Further away than this, the person is probably somewhere else.
  static const double maxKmFromArea = 15;

  final GeoPosition? position;
  final ServiceArea? area;
  final bool isEnabled;
  final ValueChanged<GeoPosition?> onChanged;

  @override
  ConsumerState<ExactPositionField> createState() => _ExactPositionFieldState();
}

class _ExactPositionFieldState extends ConsumerState<ExactPositionField> {
  bool _isLocating = false;
  String? _message;

  Future<void> _locate() async {
    setState(() {
      _isLocating = true;
      _message = null;
    });
    String? message;
    GeoPosition? position;
    try {
      position = await ref
          .read(locationServiceProvider)
          .currentPosition(isExact: true);
    } on Object catch (error) {
      if (mounted) {
        message = failureMessage(AppLocalizations.of(context), error);
      }
    }
    if (!mounted) {
      return;
    }
    final ServiceArea? area = widget.area;
    if (position != null &&
        area != null &&
        area.centroid.distanceKmTo(position) >
            ExactPositionField.maxKmFromArea) {
      position = null;
      message = AppLocalizations.of(context).addressPositionFar;
    }
    setState(() {
      _isLocating = false;
      _message = message;
    });
    if (position != null) {
      widget.onChanged(position);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final String? message = _message;

    if (widget.position != null) {
      return Row(
        children: <Widget>[
          Icon(Icons.check_circle, color: context.palette.success),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(l10n.addressPositionSaved, style: text.bodyLarge),
          ),
          AppButton(
            label: l10n.actionRemove,
            kind: AppButtonKind.text,
            isExpanded: false,
            onPressed: widget.isEnabled ? () => widget.onChanged(null) : null,
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppButton(
          label: l10n.addressPositionAdd,
          kind: AppButtonKind.secondary,
          icon: Icons.my_location,
          isLoading: _isLocating,
          onPressed: widget.isEnabled ? () => unawaited(_locate()) : null,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          message ?? l10n.addressPositionNote,
          style: text.bodyMedium?.copyWith(
            color: message == null
                ? context.palette.inkMuted
                : context.palette.warningText,
          ),
        ),
      ],
    );
  }
}
