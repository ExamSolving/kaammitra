import 'dart:async';

import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry_draft.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/job_texts.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Today, tomorrow or another day, and the part of the day.
class WhenPicker extends StatelessWidget {
  const WhenPicker({
    required this.day,
    required this.slot,
    required this.onChanged,
    super.key,
  });

  final DateTime day;
  final TimeSlot slot;
  final void Function(DateTime day, TimeSlot slot) onChanged;

  /// Keeps the part of the day when it is still possible.
  void _choose(DateTime chosen) {
    final DateTime now = DateTime.now();
    final TimeSlot? free = <TimeSlot>[
      slot,
      ...TimeSlot.values,
    ].where((TimeSlot item) => isPossibleTime(now, chosen, item)).firstOrNull;
    if (free != null) {
      onChanged(chosen, free);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime tomorrow = DateTime(now.year, now.month, now.day + 1);
    final bool isOther = day.isAfter(tomorrow);

    Future<void> chooseOther() async {
      final DateTime? chosen = await showDatePicker(
        context: context,
        helpText: l10n.enquiryWhen,
        initialDate: isOther ? day : tomorrow,
        firstDate: today,
        lastDate: DateTime(
          now.year,
          now.month,
          now.day + EnquiryRules.daysAhead,
        ),
      );
      if (chosen != null) {
        _choose(chosen);
      }
    }

    final String Function(DateTime) shortDay = MaterialLocalizations.of(
      context,
    ).formatShortMonthDay;
    final bool canToday = TimeSlot.values.any(
      (TimeSlot item) => isPossibleTime(now, today, item),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SectionLabel(l10n.enquiryWhen),
        _TileRow(
          children: <Widget>[
            if (canToday)
              _Tile(
                label: l10n.dayToday,
                body: shortDay(today),
                icon: Icons.today_outlined,
                isSelected: DateUtils.isSameDay(day, today),
                onTap: () => _choose(today),
              ),
            _Tile(
              label: l10n.dayTomorrow,
              body: shortDay(tomorrow),
              icon: Icons.event_outlined,
              isSelected: DateUtils.isSameDay(day, tomorrow),
              onTap: () => _choose(tomorrow),
            ),
            _Tile(
              label: isOther ? dayText(context, day) : l10n.dayOther,
              icon: Icons.calendar_month_outlined,
              isSelected: isOther,
              onTap: () => unawaited(chooseOther()),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        _TileRow(
          children: <Widget>[
            for (final TimeSlot item in TimeSlot.values)
              _Tile(
                label: slotText(l10n, item),
                icon: switch (item) {
                  TimeSlot.morning => Icons.wb_twilight,
                  TimeSlot.afternoon => Icons.wb_sunny_outlined,
                  TimeSlot.evening => Icons.nights_stay_outlined,
                },
                isSelected: item == slot,
                onTap: isPossibleTime(now, day, item)
                    ? () => onChanged(day, item)
                    : null,
              ),
          ],
        ),
      ],
    );
  }
}

/// Tiles of the same size side by side; below each other with large text.
class _TileRow extends StatelessWidget {
  const _TileRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) > 1.3
      ? Column(spacing: AppSpacing.sm, children: children)
      : IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: <Widget>[
              for (final Widget child in children) Expanded(child: child),
            ],
          ),
        );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
    this.body,
  });

  final String label;
  final String? body;
  final IconData icon;
  final bool isSelected;

  /// Null when this time is over.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String? body = this.body;
    final Color color = onTap == null
        ? context.palette.inputBorder
        : isSelected
        ? colors.primary
        : context.palette.ink;
    return Semantics(
      button: true,
      selected: isSelected,
      enabled: onTap != null,
      child: Material(
        color: onTap == null
            ? context.palette.canvas
            : isSelected
            ? colors.primaryContainer
            : context.palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          side: BorderSide(
            color: isSelected && onTap != null
                ? colors.primary
                : context.palette.border,
            width: isSelected && onTap != null ? 1.8 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  icon,
                  size: 22,
                  color: isSelected || onTap == null
                      ? color
                      : context.palette.inkMuted,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: text.labelLarge?.copyWith(color: color),
                ),
                if (body != null)
                  Text(
                    body,
                    textAlign: TextAlign.center,
                    style: text.labelMedium?.copyWith(
                      color: context.palette.inkMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
