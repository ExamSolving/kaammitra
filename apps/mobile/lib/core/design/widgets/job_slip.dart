import 'package:flutter/services.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// What a slip shows. Enquiry and booking states are mapped to these.
enum JobSlipStatus {
  waiting(Icons.schedule),
  accepted(Icons.check),
  inProgress(Icons.handyman),
  needsConfirmation(Icons.help_outline),
  completed(Icons.done_all),
  closed(Icons.close),
  disputed(Icons.error_outline);

  const JobSlipStatus(this.icon);

  final IconData icon;

  /// The coloured edge on the left.
  Color strip(AppPalette palette) => switch (this) {
    waiting || needsConfirmation => AppColors.amber,
    inProgress => AppColors.orange,
    closed => palette.borderStrong,
    accepted || completed || disputed => foreground(palette),
  };

  Color foreground(AppPalette palette) => switch (this) {
    waiting || needsConfirmation => palette.warningText,
    accepted => palette.primary,
    inProgress => palette.orangeDeep,
    completed => palette.success,
    closed => palette.inkMuted,
    disputed => palette.error,
  };

  Color background(AppPalette palette) => switch (this) {
    waiting || needsConfirmation => palette.warningSoft,
    accepted => palette.primarySoft,
    inProgress => palette.orangeSoft,
    completed => palette.successSoft,
    closed => palette.canvas,
    disputed => palette.errorSoft,
  };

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

/// The digital kaam ki parchi, drawn like a ticket. Customer and worker see the same slip as a job
/// moves forward. Use it only for enquiries and bookings.
class JobSlip extends StatefulWidget {
  const JobSlip({
    required this.number,
    required this.status,
    required this.service,
    required this.person,
    required this.timeText,
    this.icon = Icons.handyman_outlined,
    this.iconColor,
    this.iconBackground,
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

  /// Stands for the service.
  final IconData icon;
  final Color? iconColor;
  final Color? iconBackground;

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
    final bool isStill = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      button: widget.onTap != null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.card),
          boxShadow: context.palette.cardShadow,
        ),
        child: Material(
          color: context.palette.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
            side: BorderSide(color: context.palette.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: widget.status.strip(context.palette)),
              duration: isStill ? Duration.zero : AppDurations.screen,
              builder: (BuildContext context, Color? strip, Widget? child) =>
                  DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(
                          color: strip ?? widget.status.strip(context.palette),
                          width: 4,
                        ),
                      ),
                    ),
                    child: child,
                  ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      14,
                      14,
                      AppSpacing.screen,
                      10,
                    ),
                    child: _top(context, l10n, isStill: isStill),
                  ),
                  const _Perforation(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      14,
                      8,
                      AppSpacing.screen,
                      14,
                    ),
                    child: _bottom(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _top(
    BuildContext context,
    AppLocalizations l10n, {
    required bool isStill,
  }) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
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
                child: StatusPill(
                  key: ValueKey<JobSlipStatus>(widget.status),
                  icon: widget.status.icon,
                  color: widget.status.foreground(context.palette),
                  background: widget.status.background(context.palette),
                  label: widget.statusLabel ?? widget.status.label(l10n),
                ),
              ),
              Text(
                l10n.slipNumber(widget.number),
                style: text.labelMedium?.copyWith(
                  color: context.palette.inkMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            IconBadge(
              icon: widget.icon,
              size: 46,
              color: widget.iconColor,
              background: widget.iconBackground,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(widget.service, style: text.titleMedium),
                  Text(
                    widget.person,
                    style: text.bodyMedium?.copyWith(
                      color: context.palette.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.onTap != null)
              Icon(Icons.chevron_right, color: context.palette.borderStrong),
          ],
        ),
      ],
    );
  }

  Widget _bottom(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(
              Icons.calendar_today_outlined,
              size: 16,
              color: context.palette.inkMuted,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                widget.timeText,
                style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        if (widget.actionLabel != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          AppButton(label: widget.actionLabel!, onPressed: widget.onAction),
        ],
      ],
    );
  }
}

/// Where a paper slip would be torn: a dashed line between two small bites.
class _Perforation extends StatelessWidget {
  const _Perforation();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 16,
    child: CustomPaint(painter: _PerforationPainter(context.palette)),
  );
}

class _PerforationPainter extends CustomPainter {
  const _PerforationPainter(this.palette);

  final AppPalette palette;

  static const double _bite = 8;

  @override
  void paint(Canvas canvas, Size size) {
    final double y = size.height / 2;
    final Paint line = Paint()
      ..color = palette.inputBorder
      ..strokeWidth = 1.2;
    for (double x = _bite + 8; x < size.width - _bite - 8; x += 8) {
      canvas.drawLine(Offset(x, y), Offset(x + 4, y), line);
    }
    // The left bite also cuts into the coloured edge.
    for (final double x in <double>[-4, size.width]) {
      canvas
        ..drawCircle(Offset(x, y), _bite, Paint()..color = palette.canvas)
        ..drawCircle(
          Offset(x, y),
          _bite,
          Paint()
            ..color = palette.border
            ..style = PaintingStyle.stroke,
        );
    }
  }

  @override
  bool shouldRepaint(_PerforationPainter oldDelegate) =>
      oldDelegate.palette != palette;
}
