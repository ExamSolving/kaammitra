import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The way of a job in four steps, from the request to the end.
class JobProgress extends StatelessWidget {
  const JobProgress({required this.status, super.key});

  /// Null while the worker has not answered.
  final BookingStatus? status;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    // How many steps are behind us; the next one is going on now.
    final int done = switch (status) {
      null => 1,
      BookingStatus.confirmed => 2,
      BookingStatus.inProgress || BookingStatus.disputed => 2,
      BookingStatus.awaitingConfirmation => 3,
      BookingStatus.completed || BookingStatus.cancelled => 4,
    };
    final List<(IconData, String)> steps = <(IconData, String)>[
      (Icons.send_outlined, l10n.progressSent),
      (Icons.handshake_outlined, l10n.progressAgreed),
      (Icons.handyman_outlined, l10n.progressWork),
      (Icons.done_all, l10n.progressDone),
    ];
    // The state is also in words on the slip above.
    return ExcludeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final (int index, (IconData, String) step) in steps.indexed)
            Expanded(
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      _line(isOn: index <= done, isHidden: index == 0),
                      _dot(context, step.$1, index, done),
                      _line(
                        isOn: index < done,
                        isHidden: index == steps.length - 1,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    step.$2,
                    textAlign: TextAlign.center,
                    style: text.labelMedium?.copyWith(
                      color: index <= done
                          ? context.palette.ink
                          : context.palette.borderStrong,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static Widget _dot(BuildContext context, IconData icon, int index, int done) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final bool isDone = index < done;
    final bool isNow = index == done;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isDone
            ? colors.primary
            : isNow
            ? colors.primaryContainer
            : context.palette.canvas,
        border: Border.all(
          color: isDone || isNow ? colors.primary : context.palette.border,
          width: isNow ? 2 : 1,
        ),
      ),
      child: Icon(
        isDone ? Icons.check : icon,
        size: 18,
        color: isDone
            ? colors.onPrimary
            : isNow
            ? colors.primary
            : context.palette.borderStrong,
      ),
    );
  }

  static Widget _line({required bool isOn, required bool isHidden}) => Expanded(
    child: Builder(
      builder: (BuildContext context) => Container(
        height: 2,
        color: isHidden
            ? Colors.transparent
            : isOn
            ? Theme.of(context).colorScheme.primary
            : context.palette.border,
      ),
    ),
  );
}
