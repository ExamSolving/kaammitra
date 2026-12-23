import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_effects.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The full logo with its tagline. Use it on light backgrounds only, and do not
/// recolour or stretch it.
class BrandLogo extends StatelessWidget {
  const BrandLogo({this.width = 220, super.key});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/brand/logo.png',
      width: width,
      semanticLabel: AppLocalizations.of(context).appName,
    );
  }
}

/// Top bar with the logo mark. Without a [title] it shows the brand name.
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
    return AppBar(
      toolbarHeight: _height,
      automaticallyImplyLeading: false,
      leading: onBack == null ? null : BackButton(onPressed: onBack),
      titleSpacing: onBack == null ? AppSpacing.screen : 0,
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      shape: const Border(bottom: BorderSide(color: AppColors.border)),
      title: Row(
        children: <Widget>[
          Image.asset(
            'assets/brand/mark.png',
            height: 36,
            excludeFromSemantics: true,
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: title == null
                ? Image.asset(
                    'assets/brand/wordmark.png',
                    height: 24,
                    semanticLabel: AppLocalizations.of(context).appName,
                  )
                : Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
        ],
      ),
      actions: actions,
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
        margin: const EdgeInsets.only(right: AppSpacing.screen),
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

/// Navy panel with the orange curve from the logo. At most one on a screen.
class BrandHero extends StatelessWidget {
  const BrandHero({required this.title, required this.body, super.key});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: AppEffects.brand,
        borderRadius: BorderRadius.circular(AppRadius.sheet),
        boxShadow: AppEffects.card,
      ),
      child: CustomPaint(
        painter: const _SwooshPainter(),
        child: Padding(
          // The space on the right keeps text away from the curve.
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg + 56,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: text.titleLarge?.copyWith(color: AppColors.surface),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                body,
                style: text.bodyMedium?.copyWith(color: AppColors.onNavyMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwooshPainter extends CustomPainter {
  const _SwooshPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Path path = Path()
      ..moveTo(w * 0.5, h)
      ..quadraticBezierTo(w * 0.9, h * 0.82, w, h * 0.22)
      ..lineTo(w, h * 0.36)
      ..quadraticBezierTo(w * 0.92, h * 0.94, w * 0.5, h)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          colors: <Color>[AppColors.orange, AppColors.amber],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_SwooshPainter oldDelegate) => false;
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
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Icon(icon, size: size / 2, color: color ?? colors.primary),
    );
  }
}
