import 'dart:async';

import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SectionLabel(l10n.enquiryWhen),
        Wrap(
          spacing: AppSpacing.sm,
          children: <Widget>[
            if (TimeSlot.values.any(
              (TimeSlot item) => isPossibleTime(now, today, item),
            ))
              ChoiceChip(
                label: Text(l10n.dayToday),
                selected: DateUtils.isSameDay(day, today),
                onSelected: (_) => _choose(today),
              ),
            ChoiceChip(
              label: Text(l10n.dayTomorrow),
              selected: DateUtils.isSameDay(day, tomorrow),
              onSelected: (_) => _choose(tomorrow),
            ),
            ChoiceChip(
              avatar: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(isOther ? dayText(context, day) : l10n.dayOther),
              selected: isOther,
              onSelected: (_) => unawaited(chooseOther()),
            ),
          ],
        ),
        Wrap(
          spacing: AppSpacing.sm,
          children: <Widget>[
            for (final TimeSlot item in TimeSlot.values)
              ChoiceChip(
                label: Text(slotText(l10n, item)),
                selected: item == slot,
                onSelected: isPossibleTime(now, day, item)
                    ? (_) => onChanged(day, item)
                    : null,
              ),
          ],
        ),
      ],
    );
  }
}
