import 'package:flutter/services.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// What a slip shows. Enquiry and booking states are mapped to these.
enum JobSlipStatus {
  waiting(
    Icons.schedule,
    AppColors.amber,
    AppColors.warningText,
    AppColors.warningSoft,
  ),
  accepted(
    Icons.check,
    AppColors.primary,
    AppColors.primary,
    AppColors.primarySoft,
  ),
  inProgress(
    Icons.handyman,
    AppColors.orange,
    AppColors.orangeDeep,
    AppColors.orangeSoft,
  ),
  needsConfirmation(
    Icons.help_outline,
    AppColors.amber,
    AppColors.warningText,
    AppColors.warningSoft,
  ),
  completed(
    Icons.done_all,
    AppColors.success,
    AppColors.success,
    AppColors.successSoft,
  ),
  closed(
    Icons.close,
    AppColors.borderStrong,
    AppColors.inkMuted,
    AppColors.canvas,
  ),
  disputed(
    Icons.error_outline,
    AppColors.error,
    AppColors.error,
    AppColors.errorSoft,
  );

  const JobSlipStatus(this.icon, this.strip, this.foreground, this.background);

  final IconData icon;
  final Color strip;
  final Color foreground;
  final Color background;

  String label(AppLocalizations l10n) => switch (this) {
    waiting => l10n.slipWaiting,
    accepted => l10n.slipAccepted,
    inProgress => l10n.slipInProgress,
    needsConfirmation => l10n.slipNeedsConfirmation,
    completed => l10n.slipCompleted,
    closed => l10n.slipClosed,
    disputed => l10n.slipDisputed,
  };
}

/// The digital kaam ki parchi. Customer and worker see the same slip as a job
/// moves forward. Use it only for enquiries and bookings.
class JobSlip extends StatefulWidget {
  const JobSlip({
    required this.number,
    required this.status,
    required this.service,
    required this.person,
    required this.timeText,
    this.statusLabel,
    this.actionLabel,
    this.onAction,
    this.onTap,
    super.key,
  });

  final String number;
  final JobSlipStatus status;
  final String service;
  final String person;
  final String timeText;

  /// More exact than the usual word for the [status].
  final String? statusLabel;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onTap;

  @override
  State<JobSlip> createState() => _JobSlipState();
}

class _JobSlipState extends State<JobSlip> {
  @override
  void didUpdateWidget(JobSlip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.number == widget.number &&
        oldWidget.status != widget.status &&
        widget.status == JobSlipStatus.accepted) {
      HapticFeedback.mediumImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final bool isStill = MediaQuery.disableAnimationsOf(context);

    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: widget.status.strip),
      duration: isStill ? Duration.zero : AppDurations.screen,
      builder: (BuildContext context, Color? strip, Widget? child) =>
          CustomPaint(
            painter: _SlipPainter(strip: strip ?? widget.status.strip),
            child: child,
          ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              _SlipPainter.stripWidth + AppSpacing.screen,
              AppSpacing.screen,
              AppSpacing.screen,
              AppSpacing.screen + _SlipPainter.toothHeight,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    AnimatedSwitcher(
                      duration: isStill ? Duration.zero : AppDurations.screen,
                      transitionBuilder:
                          (Widget child, Animation<double> animation) =>
                              ScaleTransition(
                                scale: Tween<double>(
                                  begin: 1.3,
                                  end: 1,
                                ).animate(animation),
                                child: FadeTransition(
                                  opacity: animation,
                                  child: child,
                                ),
                              ),
                      child: _Stamp(
                        key: ValueKey<JobSlipStatus>(widget.status),
                        status: widget.status,
                        label: widget.statusLabel ?? widget.status.label(l10n),
                      ),
                    ),
                    Text(
                      l10n.slipNumber(widget.number),
                      style: text.labelMedium?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(widget.service, style: text.titleMedium),
                Text(widget.person, style: text.bodyLarge),
                Text(
                  widget.timeText,
                  style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
                ),
                if (widget.actionLabel != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.screen),
                  AppButton(
                    label: widget.actionLabel!,
                    onPressed: widget.onAction,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.status, required this.label, super.key});

  final JobSlipStatus status;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: status.background,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(status.icon, size: 16, color: status.foreground),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: status.foreground),
            ),
          ),
        ],
      ),
    );
  }
}

/// Paper with rounded top corners, a torn lower edge and a status strip.
class _SlipPainter extends CustomPainter {
  const _SlipPainter({required this.strip});

  static const double stripWidth = 6;
  static const double toothHeight = 6;
  static const double _toothWidth = 12;

  final Color strip;

  @override
  void paint(Canvas canvas, Size size) {
    const double radius = AppRadius.card;
    final double base = size.height - toothHeight;
    final int teeth = (size.width / _toothWidth).floor().clamp(1, 1000);
    final double tooth = size.width / teeth;

    final Path path = Path()
      ..moveTo(0, base)
      ..lineTo(0, radius)
      ..arcToPoint(
        const Offset(radius, 0),
        radius: const Radius.circular(radius),
      )
      ..lineTo(size.width - radius, 0)
      ..arcToPoint(
        Offset(size.width, radius),
        radius: const Radius.circular(radius),
      )
      ..lineTo(size.width, base);
    for (int i = teeth; i > 0; i--) {
      path
        ..lineTo((i - 0.5) * tooth, size.height)
        ..lineTo((i - 1) * tooth, base);
    }
    path.close();

    canvas
      ..drawPath(path, Paint()..color = AppColors.surface)
      ..save()
      ..clipPath(path)
      ..drawRect(
        Rect.fromLTWH(0, 0, stripWidth, size.height),
        Paint()..color = strip,
      )
      ..restore()
      ..drawPath(
        path,
        Paint()
          ..color = AppColors.border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
  }

  @override
  bool shouldRepaint(_SlipPainter oldDelegate) => oldDelegate.strip != strip;
}
