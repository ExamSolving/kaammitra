import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/select_field.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/working_hours.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/section_form.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/worker_labels.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Working days, and one time for all of them.
class HoursForm extends ConsumerStatefulWidget {
  const HoursForm({
    required this.initial,
    required this.saveLabel,
    required this.onSaved,
    super.key,
  });

  final WorkingHours initial;
  final String saveLabel;
  final ValueChanged<bool> onSaved;

  @override
  ConsumerState<HoursForm> createState() => _HoursFormState();
}

class _HoursFormState extends ConsumerState<HoursForm> {
  late WorkingHours _hours = widget.initial;
  bool _showErrors = false;

  Future<void> _chooseTime({required bool isStart}) async {
    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: timeOfDay(isStart ? _hours.from : _hours.to),
    );
    if (time != null && mounted) {
      final DayMinutes minutes = time.hour * 60 + time.minute;
      setState(
        () => _hours = isStart
            ? _hours.copyWith(from: minutes)
            : _hours.copyWith(to: minutes),
      );
    }
  }

  Future<bool?> _save() async {
    if (!_hours.isValid) {
      setState(() => _showErrors = true);
      return null;
    }
    await ref.read(workerRepositoryProvider).saveHours(_hours);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);

    return SectionForm(
      saveLabel: widget.saveLabel,
      onSave: _save,
      onSaved: widget.onSaved,
      builder: (BuildContext context, {required bool isEnabled}) {
        Widget time(
          String label,
          DayMinutes minutes, {
          required bool isStart,
        }) => Expanded(
          child: SelectBox(
            caption: label,
            value: timeOfDay(minutes).format(context),
            onTap: isEnabled
                ? () => unawaited(_chooseTime(isStart: isStart))
                : null,
          ),
        );

        return <Widget>[
          FormSection(
            title: l10n.workerDays,
            icon: Icons.calendar_today_outlined,
            children: <Widget>[
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  for (final Weekday day in Weekday.values)
                    FilterChip(
                      label: Text(day.short(l10n)),
                      selected: _hours.days.contains(day),
                      onSelected: isEnabled
                          ? (bool isChosen) => setState(
                              () => _hours = _hours.copyWith(
                                days: isChosen
                                    ? <Weekday>{..._hours.days, day}
                                    : _hours.days.difference(<Weekday>{day}),
                              ),
                            )
                          : null,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.sm,
                children: <Widget>[
                  time(l10n.workerFrom, _hours.from, isStart: true),
                  time(l10n.workerTo, _hours.to, isStart: false),
                ],
              ),
              if (_showErrors && !_hours.isValid)
                FieldError(l10n.workerHoursError),
            ],
          ),
        ];
      },
    );
  }
}
