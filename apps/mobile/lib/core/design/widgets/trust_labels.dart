import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Shown only after checks by staff. It is never part of a paid plan.
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return _IconLabel(
      icon: Icons.verified,
      iconColor: context.palette.primary,
      label: AppLocalizations.of(context).verifiedBadge,
      textColor: context.palette.primary,
    );
  }
}

/// Every paid position must carry this label.
class SponsoredLabel extends StatelessWidget {
  const SponsoredLabel({super.key});

  @override
  Widget build(BuildContext context) {
    return _IconLabel(
      icon: Icons.campaign_outlined,
      iconColor: context.palette.inkMuted,
      label: AppLocalizations.of(context).sponsoredLabel,
      textColor: context.palette.inkMuted,
    );
  }
}

class RatingLabel extends StatelessWidget {
  const RatingLabel({required this.rating, required this.count, super.key});

  final double rating;
  final int count;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String value = rating.toStringAsFixed(1);
    return Semantics(
      label: count == 0 ? l10n.ratingNone : l10n.ratingSemantics(value, count),
      excludeSemantics: true,
      child: _IconLabel(
        icon: count == 0 ? Icons.star_border_rounded : Icons.star_rounded,
        iconColor: AppColors.amber,
        label: count == 0 ? l10n.ratingNone : '$value ($count)',
        textColor: context.palette.ink,
      ),
    );
  }
}

class _IconLabel extends StatelessWidget {
  const _IconLabel({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.textColor,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(color: textColor),
          ),
        ),
      ],
    );
  }
}
