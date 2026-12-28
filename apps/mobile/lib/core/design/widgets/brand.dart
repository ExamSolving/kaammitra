import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_effects.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The full logo with its tagline. Its dark blue needs a light background, so in
/// the dark theme it stands on a white card. Do not recolour or stretch it.
class BrandLogo extends StatelessWidget {
  const BrandLogo({this.width = 220, super.key});

  final double width;

  @override
  Widget build(BuildContext context) {
    final Widget logo = Image.asset(
      'assets/brand/logo.png',
      width: width,
      semanticLabel: AppLocalizations.of(context).appName,
    );
    return context.palette.isDark
        ? Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.onBrand,
              borderRadius: BorderRadius.circular(AppRadius.sheet),
            ),
            child: logo,
          )
        : logo;
  }
}

/// Top bar of a page. Without a [title] it shows the brand; main tabs have a
/// large title, and pages below them a back arrow.
class BrandAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BrandAppBar({this.title, this.actions, this.onBack, super.key});

  static const double _height = 60;

  final String? title;
  final List<Widget>? actions;

  /// Shows a back arrow when set.
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(_height);

  @override
  Widget build(BuildContext context) {
    final String? title = this.title;
    final TextTheme text = Theme.of(context).textTheme;
    return AppBar(
      toolbarHeight: _height,
      automaticallyImplyLeading: false,
      leadingWidth: 60,
      leading: onBack == null
          ? null
          : Center(
              child: BackButton(
                onPressed: onBack,
                style: IconButton.styleFrom(
                  backgroundColor: context.palette.surface,
                  side: BorderSide(color: context.palette.border),
                  minimumSize: const Size.square(42),
                ),
              ),
            ),
      titleSpacing: onBack == null ? AppSpacing.screen : AppSpacing.xs,
      title: title == null
          ? const BrandMark()
          : Text(
              title,
              style: onBack == null
                  ? text.titleLarge?.copyWith(fontSize: 24, height: 32 / 24)
                  : text.titleMedium?.copyWith(fontSize: 18),
            ),
      actions: <Widget>[
        ...?actions,
        if (actions != null) const SizedBox(width: AppSpacing.sm),
      ],
    );
  }
}

/// Logo mark and name in one line.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key});

  @override
  Widget build(BuildContext context) {
    final bool isDark = context.palette.isDark;
    final Widget mark = Image.asset(
      'assets/brand/mark.png',
      height: isDark ? 26 : 34,
      excludeFromSemantics: true,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (isDark)
          // The mark keeps its own colours, as on the app icon.
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.onBrand,
              borderRadius: BorderRadius.circular(AppRadius.small),
            ),
            child: mark,
          )
        else
          mark,
        SizedBox(width: isDark ? 10 : AppSpacing.sm),
        Flexible(
          child: Image.asset(
            isDark
                ? 'assets/brand/wordmark_dark.png'
                : 'assets/brand/wordmark.png',
            height: 22,
            semanticLabel: AppLocalizations.of(context).appName,
          ),
        ),
      ],
    );
  }
}

/// Small rounded label, for example "Worker mode" in the top bar.
class ModePill extends StatelessWidget {
  const ModePill({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        margin: const EdgeInsets.only(
          left: AppSpacing.xs,
          right: AppSpacing.sm,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        decoration: ShapeDecoration(
          color: colors.primaryContainer,
          shape: const StadiumBorder(),
        ),
        child: Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: colors.primary),
        ),
      ),
    );
  }
}

/// Panel in the colours of the mode, with the curve from the logo. At most one
/// on a screen.
class BrandHero extends StatelessWidget {
  const BrandHero({
    required this.title,
    required this.body,
    this.child,
    super.key,
  });

  final String title;
  final String body;

  /// Something to do, below the words.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Widget? child = this.child;
    return BrandPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            // The space on the right keeps text away from the curve.
            padding: const EdgeInsets.only(right: 48),
            child: Text(
              title,
              style: text.headlineMedium?.copyWith(
                fontSize: 24,
                height: 32 / 24,
                color: AppColors.onBrand,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Padding(
            padding: const EdgeInsets.only(right: 72),
            child: Text(
              body,
              style: text.bodyMedium?.copyWith(color: AppColors.onNavyMuted),
            ),
          ),
          if (child != null) ...<Widget>[
            const SizedBox(height: AppSpacing.screen),
            child,
          ],
        ],
      ),
    );
  }
}

/// The coloured surface behind [BrandHero] and other leading parts.
class BrandPanel extends StatelessWidget {
  const BrandPanel({
    required this.child,
    this.isWorker = false,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    super.key,
  });

  final Widget child;
  final bool isWorker;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      gradient: isWorker ? AppEffects.worker : AppEffects.brand,
      borderRadius: BorderRadius.circular(AppRadius.sheet),
      boxShadow: context.palette.raisedShadow,
    ),
    child: CustomPaint(
      painter: _SwooshPainter(isWorker: isWorker),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

/// The curve of the logo in the corner, and two quiet rings.
class _SwooshPainter extends CustomPainter {
  const _SwooshPainter({required this.isWorker});

  final bool isWorker;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final Paint ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..color = AppColors.onBrand.withValues(alpha: 0.05);
    canvas
      ..drawCircle(Offset(w - 30, 16), 74, ring)
      ..drawCircle(Offset(w - 30, 16), 122, ring);

    // Fixed measures, so the curve keeps its form on high panels.
    final Path path = Path()
      ..moveTo(w - 108, 0)
      ..quadraticBezierTo(w - 38, 24, w, 92)
      ..lineTo(w, 74)
      ..quadraticBezierTo(w - 26, 18, w - 78, 0)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          colors: isWorker
              ? const <Color>[AppColors.amber, AppColors.amber]
              : const <Color>[AppColors.orange, AppColors.amber],
        ).createShader(Rect.fromLTWH(w - 108, 0, 108, 92)),
    );
  }

  @override
  bool shouldRepaint(_SwooshPainter oldDelegate) =>
      oldDelegate.isWorker != isWorker;
}

/// Icon on a soft tinted square, used in cards and tiles.
class IconBadge extends StatelessWidget {
  const IconBadge({
    required this.icon,
    this.size = 52,
    this.color,
    this.background,
    super.key,
  });

  final IconData icon;
  final double size;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? colors.primaryContainer,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, size: size / 2, color: color ?? colors.primary),
    );
  }
}
